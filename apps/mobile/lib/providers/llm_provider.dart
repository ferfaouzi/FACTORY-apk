import 'dart:convert';

import 'package:dio/dio.dart';

import '../domain/drafts.dart';
import '../domain/idea_templates.dart';
import '../domain/scene_models.dart';
import 'content_provider.dart';

class LlmConfig {
  const LlmConfig({
    required this.baseUrl,
    required this.model,
    required this.apiKey,
  });
  final String baseUrl;
  final String model;
  final String apiKey;

  bool get ready => baseUrl.isNotEmpty && model.isNotEmpty && apiKey.isNotEmpty;

  /// Le trafic en clair n'est accepté que vers la machine locale.
  bool get secure {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'https' ||
        (uri.scheme == 'http' &&
            const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host));
  }
}

typedef UsageCallback = Future<void> Function(int? input, int? output);

/// Fournisseur de texte distant, au format « /chat/completions » compatible
/// OpenAI que proposent plusieurs services et serveurs locaux.
class LlmProvider implements ContentProvider {
  LlmProvider(this.config, {Dio? dio, this.onUsage, this.retryDelay})
    : _dio = dio ?? Dio();

  final LlmConfig config;
  final UsageCallback? onUsage;
  final Duration? retryDelay;
  final Dio _dio;

  @override
  String get origin => 'llm';

  static const _languages = {
    'tn': 'Tunisian Arabic dialect (derja), Arabic script, natural and local',
    'ar': 'Modern Standard Arabic',
    'fr': 'French',
    'en': 'English',
  };

  static const _rules =
      'You write original short vertical videos. Never invent statistics, '
      'news, quotes or sources; when a fact must be checked, put it in square '
      'brackets. No misleading clickbait, no real private persons, no begging '
      'for likes. Reply with one JSON object only, no markdown.';

  @override
  Future<List<IdeaDraft>> ideas(IdeaRequest r) async {
    final strategies = r.strategies.isEmpty
        ? Strategy.values
        : r.strategies.toList();
    final json = await _ask(
      'Give ${r.count} distinct video ideas.\nTopic: ${r.subject}\n'
      'Category: ${r.categoryName}\nCountry: ${r.country}\n'
      'Audience: ${r.audience}\nDuration: ${r.durationSec} s\n'
      'Write in: ${_languages[r.language]}\n'
      'Avoid ideas close to: ${jsonEncode(r.existingTitles.take(40).toList())}\n'
      'JSON: {"ideas":[{"title":"","hook":"max 8 words","summary":"max 25 words",'
      '"strategy":"one of ${strategies.map((s) => s.name).join('|')}"}]}',
    );
    final list = json['ideas'];
    if (list is! List) throw const ProviderException('errLlmFormat');
    return [
      for (final m in list.whereType<Map>())
        if ('${m['title'] ?? ''}'.trim().isNotEmpty)
          IdeaDraft(
            title: '${m['title']}'.trim(),
            hook: '${m['hook'] ?? ''}'.trim(),
            summary: '${m['summary'] ?? ''}'.trim(),
            strategy:
                Strategy.values.asNameMap()['${m['strategy']}'] ??
                strategies.first,
          ),
    ].take(r.count).toList();
  }

  static final _sceneShape =
      '{"seconds":5,"narration":"","caption":"max 10 words",'
      '${SceneDirection.fields.map((f) => '"$f":""').join(',')}}';

  String _brief(ScriptRequest r) =>
      'Title: ${r.title}\nHook: ${r.hook}\nSummary: ${r.summary}\n'
      'Topic: ${r.topic}\nStrategy: ${r.strategy.name}\n'
      'Total duration: ${r.durationSec} s\n'
      'Write narration, captions, titles and description in: '
      '${_languages[r.language]}\n';

  @override
  Future<ScriptDraft> script(ScriptRequest r) async {
    final json = await _ask(
      '${_brief(r)}Write the full storyboard. The first scene is the hook and '
      'lasts at most 3 seconds. End with a natural question.\n'
      'JSON: {"altTitles":["5 titles"],"description":"","hashtags":["#..."],'
      '"scenes":[$_sceneShape]}',
    );
    final list = json['scenes'];
    if (list is! List || list.isEmpty) {
      throw const ProviderException('errLlmFormat');
    }
    final hashtags = json['hashtags'];
    return ScriptDraft(
      altTitles: [
        if (json['altTitles'] case final List l) ...l.map((e) => '$e'),
      ],
      description: '${json['description'] ?? ''}',
      hashtags: hashtags is List ? hashtags.join(' ') : '${hashtags ?? ''}',
      scenes: [
        for (final (i, m) in list.whereType<Map>().indexed) _scene(m, i),
      ],
    );
  }

  @override
  Future<SceneDraft> scene(
    ScriptRequest r,
    List<SceneDraft> all,
    int index,
  ) async {
    final json = await _ask(
      '${_brief(r)}Current captions: '
      '${jsonEncode([for (final s in all) s.caption])}\n'
      'Rewrite only scene ${index + 1} with a different idea that still fits. '
      'Keep ${all[index].durationMs / 1000} seconds.\nJSON: $_sceneShape',
    );
    return _scene(json, index);
  }

  SceneDraft _scene(Map<dynamic, dynamic> m, int index) {
    final seconds = num.tryParse('${m['seconds']}') ?? 5;
    return SceneDraft(
      durationMs: (seconds * 1000).round().clamp(500, 60000).toInt(),
      narration: '${m['narration'] ?? ''}',
      caption: '${m['caption'] ?? ''}',
      direction: SceneDirection.fromMap(m.cast<String, dynamic>()),
      edit: SceneEdit(
        motion: Motion.values[1 + index % 4],
        transition: index == 0 ? SceneTransition.cut : SceneTransition.fade,
      ),
    );
  }

  /// Une relance au plus, et seulement sur 429, 5xx ou connexion impossible :
  /// une réponse perdue après envoi peut avoir été facturée.
  Future<Map<String, dynamic>> _ask(String prompt) async {
    if (!config.ready) throw const ProviderException('errLlmMissing');
    if (!config.secure) throw const ProviderException('errLlmInsecure');
    final url =
        '${config.baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions';
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          url,
          data: {
            'model': config.model,
            'messages': [
              {'role': 'system', 'content': _rules},
              {'role': 'user', 'content': prompt},
            ],
          },
          options: Options(
            headers: {'Authorization': 'Bearer ${config.apiKey}'},
            connectTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(minutes: 3),
          ),
        );
        final body = response.data ?? const {};
        final usage = body['usage'];
        await onUsage?.call(
          usage is Map ? (usage['prompt_tokens'] as num?)?.toInt() : null,
          usage is Map ? (usage['completion_tokens'] as num?)?.toInt() : null,
        );
        final choices = body['choices'];
        final first = choices is List ? choices.firstOrNull : null;
        final message = first is Map ? first['message'] : null;
        final content = message is Map ? message['content'] : null;
        return parseJsonObject('${content ?? ''}');
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        final canRetry =
            code == 429 ||
            (code != null && code >= 500) ||
            e.type == DioExceptionType.connectionError;
        if (canRetry && attempt == 0) {
          await Future<void>.delayed(retryDelay ?? const Duration(seconds: 2));
          continue;
        }
        // Le message de Dio peut contenir les en-têtes : on ne garde que le code.
        throw switch (code) {
          401 || 403 => ProviderException('errLlmAuth', 'HTTP $code'),
          429 => const ProviderException('errLlmQuota', 'HTTP 429'),
          final int c => ProviderException('errLlmHttp', 'HTTP $c'),
          null => ProviderException('errNetwork', e.type.name),
        };
      }
    }
  }
}

/// Accepte un objet JSON entouré de texte ou d'un bloc de code.
Map<String, dynamic> parseJsonObject(String text) {
  final start = text.indexOf('{'), end = text.lastIndexOf('}');
  if (start >= 0 && end > start) {
    try {
      final value = jsonDecode(text.substring(start, end + 1));
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      // Traité ci-dessous.
    }
  }
  throw const ProviderException('errLlmFormat');
}
