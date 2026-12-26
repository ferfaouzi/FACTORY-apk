import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../providers/voice_service.dart';
import '../widgets/common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('navMore'))),
    body: ListView(
      children: [
        for (final (icon, key, path) in const [
          (Icons.category, 'categories', '/categories'),
          (Icons.download_done, 'exports', '/exports'),
          (Icons.settings, 'settings', '/settings'),
          (Icons.monitor_heart, 'diagnostics', '/diagnostics'),
          (Icons.construction, 'modules', '/modules'),
          (Icons.help_outline, 'help', '/help'),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(context.tr(key)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(path),
          ),
      ],
    ),
  );
}

/// État honnête de chaque module du cahier des charges.
class ModulesScreen extends StatelessWidget {
  const ModulesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('modules'))),
    body: ListView(
      padding: pagePadding,
      children: [
        Text(context.tr('modulesIntro')),
        gap,
        for (final (icon, key, phase) in const [
          (Icons.radar, 'modTrends', 4),
          (Icons.face, 'modCharacters', 2),
          (Icons.image, 'modImage', 2),
          (Icons.videocam, 'modVideo', 2),
          (Icons.music_note, 'modTiktok', 3),
          (Icons.calendar_month, 'modCalendar', 4),
          (Icons.smart_toy, 'modAuto', 4),
          (Icons.insights, 'modAnalytics', 5),
          (Icons.devices, 'modPlatforms', 6),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(context.tr(key)),
            subtitle: Text(context.tr('plannedPhase', phase)),
          ),
      ],
    ),
  );
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('help'))),
    body: ListView(
      padding: pagePadding,
      children: [
        for (var i = 1; i <= 7; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('help${i}Title'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(context.tr('help${i}Body')),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Vérifications réelles, exécutées à l'ouverture de l'écran.
final _diagnosticsProvider = FutureProvider.autoDispose<List<(String, String)>>((
  ref,
) async {
  Future<String> attempt(Future<String> Function() check) async {
    try {
      return await check().timeout(const Duration(seconds: 30));
    } catch (e) {
      return '✗ $e';
    }
  }

  final db = ref.watch(databaseProvider);
  final root = ref.watch(rootDirProvider);
  return [
    (
      'App',
      await attempt(() async {
        final info = await PackageInfo.fromPlatform();
        return '${info.version}+${info.buildNumber}';
      }),
    ),
    ('OS', '${Platform.operatingSystem} ${Platform.operatingSystemVersion}'),
    (
      'SQLite',
      await attempt(() async {
        final row = await db
            .customSelect(
              'SELECT sqlite_version() v, (SELECT count(*) FROM categories) c, '
              '(SELECT count(*) FROM projects) p',
            )
            .getSingle();
        return '✓ ${row.data['v']} · ${row.data['c']} cat. · '
            '${row.data['p']} proj. · v${db.schemaVersion}';
      }),
    ),
    (
      'FFmpeg',
      await attempt(() async {
        final r = await ref.read(runnerProvider).run([
          '-f', 'lavfi', '-i', 'testsrc=s=64x64:d=0.2', //
          '-c:v', 'libx264', '-f', 'null', '-',
        ]);
        return r.ok ? '✓ libx264' : '✗ ${r.log}';
      }),
    ),
    (
      'TTS',
      await attempt(() async {
        final voice = ref.read(voiceProvider);
        return [
          for (final l in VoiceService.candidates.keys)
            '$l : ${await voice.availableLocale(l) ?? '✗'}',
        ].join(' · ');
      }),
    ),
    (
      'Internet',
      await attempt(() async => (await ref.read(onlineProvider.future)).name),
    ),
    (
      'LLM',
      ref.read(llmConfigProvider).ready ? 'configuré, non testé ici' : '—',
    ),
    (
      'Stockage',
      await attempt(() async {
        var bytes = 0;
        await for (final f in root.list(recursive: true, followLinks: false)) {
          if (f is File) bytes += await f.length();
        }
        return '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo';
      }),
    ),
  ];
});

class DiagnosticsScreen extends ConsumerWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(_diagnosticsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('diagnostics')),
        actions: [
          IconButton(
            tooltip: context.tr('copyReport'),
            onPressed: report.value == null
                ? null
                : () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: report.value!
                            .map((r) => '${r.$1} : ${r.$2}')
                            .join('\n'),
                      ),
                    );
                    if (context.mounted) toast(context, 'copied');
                  },
            icon: const Icon(Icons.copy),
          ),
          IconButton(
            tooltip: context.tr('refresh'),
            onPressed: () => ref
              ..invalidate(onlineProvider)
              ..invalidate(_diagnosticsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: report.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(Icons.error_outline, '$e'),
        data: (rows) => ListView(
          children: [
            for (final (name, value) in rows)
              ListTile(
                title: Text(name),
                subtitle: SelectableText(
                  value,
                  textDirection: TextDirection.ltr,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
