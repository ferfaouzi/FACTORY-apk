import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value, ComparableExpr;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;

import '../data/database.dart';
import '../data/media_service.dart';
import '../data/render_service.dart';
import '../data/studio.dart';
import '../domain/scoring.dart';
import '../providers/content_provider.dart';
import '../providers/llm_provider.dart';
import '../providers/template_provider.dart';
import '../providers/voice_service.dart';
import '../render/ffmpeg_runner.dart';

/// Fournis au démarrage (ou par les tests).
final databaseProvider = Provider<AppDatabase>(
  (_) => throw UnimplementedError(),
);
final rootDirProvider = Provider<Directory>((_) => throw UnimplementedError());
final runnerProvider = Provider<FfmpegRunner>((_) => KitRunner());

final mediaServiceProvider = Provider(
  (ref) => MediaService(
    ref.watch(databaseProvider),
    Directory(p.join(ref.watch(rootDirProvider).path, 'media')),
  ),
);
final studioProvider = Provider(
  (ref) => Studio(ref.watch(databaseProvider), ref.watch(mediaServiceProvider)),
);
final voiceProvider = Provider(
  (ref) => VoiceService(ref.watch(mediaServiceProvider)),
);
final renderServiceProvider = Provider(
  (ref) => RenderService(
    ref.watch(databaseProvider),
    ref.watch(runnerProvider),
    Directory(p.join(ref.watch(rootDirProvider).path, 'render_cache')),
    Directory(p.join(ref.watch(rootDirProvider).path, 'exports')),
  ),
);

final settingsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(databaseProvider).watchSettings(),
);
final categoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(databaseProvider).watchCategories(),
);
final ideasProvider = StreamProvider<List<Idea>>(
  (ref) => ref.watch(databaseProvider).watchIdeas(),
);
final projectsProvider = StreamProvider<List<Project>>(
  (ref) => ref.watch(databaseProvider).watchProjects(),
);
final projectProvider = StreamProvider.family<Project?, String>(
  (ref, id) => ref.watch(databaseProvider).watchProject(id),
);
final scenesProvider = StreamProvider.family<List<Scene>, String>(
  (ref, id) => ref.watch(databaseProvider).watchScenes(id),
);
final mediaProvider = StreamProvider<List<MediaAsset>>(
  (ref) => ref.watch(databaseProvider).watchMedia(),
);
final jobsProvider = StreamProvider<List<RenderJob>>(
  (ref) => ref.watch(databaseProvider).watchJobs(),
);

/// Rendu en cours : projet et avancement réel, ou null.
typedef ActiveRender = ({String projectId, bool preview, double progress});

class RenderNotifier extends Notifier<ActiveRender?> {
  @override
  ActiveRender? build() => null;

  Future<RenderJob> start(String projectId, {required bool preview}) async {
    final service = ref.read(renderServiceProvider);
    state = (projectId: projectId, preview: preview, progress: 0);
    try {
      return await service.render(
        projectId,
        preview: preview,
        onProgress: (v) =>
            state = (projectId: projectId, preview: preview, progress: v),
      );
    } finally {
      state = null;
    }
  }

  Future<void> cancel() => ref.read(renderServiceProvider).cancel();
}

final activeRenderProvider = NotifierProvider<RenderNotifier, ActiveRender?>(
  RenderNotifier.new,
);

// Fournisseur de texte ---------------------------------------------------------

const _keyName = 'llm_api_key';
final secureStorageProvider = Provider((_) => const FlutterSecureStorage());

/// Clé saisie par l'utilisateur, chiffrée par le Keystore Android.
final llmKeyProvider = FutureProvider<String>(
  (ref) async =>
      await ref.watch(secureStorageProvider).read(key: _keyName) ?? '',
);

Future<void> saveLlmKey(WidgetRef ref, String value) async {
  final storage = ref.read(secureStorageProvider);
  value.isEmpty
      ? await storage.delete(key: _keyName)
      : await storage.write(key: _keyName, value: value);
  ref.invalidate(llmKeyProvider);
}

extension SettingsRead on Map<String, String> {
  double number(String key, [double fallback = 0]) =>
      double.tryParse((this[key] ?? '').replaceAll(',', '.')) ?? fallback;

  Map<String, double> get weights => {
    for (final e in defaultWeights.entries)
      e.key: number('weight_${e.key}', e.value),
  };
}

final llmConfigProvider = Provider<LlmConfig>((ref) {
  final s = ref.watch(settingsProvider).value ?? const {};
  return LlmConfig(
    baseUrl: s['llm_url']?.trim() ?? '',
    model: s['llm_model']?.trim() ?? '',
    apiKey: ref.watch(llmKeyProvider).value ?? '',
  );
});

const ContentProvider templateProvider = TemplateProvider();

final llmProvider = Provider<LlmProvider>((ref) {
  final config = ref.watch(llmConfigProvider);
  final db = ref.watch(databaseProvider);
  return LlmProvider(
    config,
    onUsage: (input, output) async {
      final s = await ref.read(settingsProvider.future);
      await db
          .into(db.costEntries)
          .insert(
            CostEntriesCompanion.insert(
              provider: Uri.parse(config.baseUrl).host,
              operation: config.model,
              inputTokens: Value(input),
              outputTokens: Value(output),
              estimatedCost: Value(
                ((input ?? 0) * s.number('llm_price_in') +
                        (output ?? 0) * s.number('llm_price_out')) /
                    1e6,
              ),
            ),
          );
    },
  );
});

/// Dépense estimée depuis le début du mois, avec les tarifs de l'utilisateur.
final monthCostProvider = StreamProvider<({double cost, int calls})>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final start = DateTime(now.year, now.month);
  return (db.select(
    db.costEntries,
  )..where((c) => c.createdAt.isBiggerOrEqualValue(start))).watch().map(
    (rows) => (
      cost: rows.fold(0.0, (t, r) => t + r.estimatedCost),
      calls: rows.length,
    ),
  );
});

enum LinkState { online, offline }

/// Test réel d'accès à Internet : une réponse HTTP, pas seulement le Wi-Fi.
final onlineProvider = FutureProvider.autoDispose<LinkState>((ref) async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );
  try {
    final r = await dio.get<void>(
      'https://connectivitycheck.gstatic.com/generate_204',
    );
    return r.statusCode == 204 ? LinkState.online : LinkState.offline;
  } on DioException {
    return LinkState.offline;
  } finally {
    dio.close();
  }
});
