import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:viral_factory/domain/drafts.dart';
import 'package:viral_factory/domain/idea_templates.dart';
import 'package:viral_factory/providers/content_provider.dart';
import 'package:viral_factory/providers/llm_provider.dart';

const _ideas = IdeaRequest(
  topic: 'usine',
  categoryName: '',
  language: 'tn',
  country: 'Tunisie',
  audience: '',
  durationSec: 30,
  count: 2,
);

/// Serveur local simulé : aucun service réel n'est appelé ici.
void main() {
  late HttpServer server;
  late List<(int, String)> replies;
  late List<Map<String, dynamic>> bodies;
  String? authorization;

  setUp(() async {
    bodies = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      authorization = r.headers.value('authorization');
      bodies.add(
        jsonDecode(await utf8.decodeStream(r)) as Map<String, dynamic>,
      );
      final (code, content) = replies.removeAt(0);
      r.response
        ..statusCode = code
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'choices': [
              {
                'message': {'content': content},
              },
            ],
            'usage': {'prompt_tokens': 11, 'completion_tokens': 7},
          }),
        );
      await r.response.close();
    });
  });
  tearDown(() => server.close(force: true));

  LlmProvider provider({
    String? url,
    String key = 'secret',
    UsageCallback? onUsage,
  }) => LlmProvider(
    LlmConfig(
      baseUrl: url ?? 'http://127.0.0.1:${server.port}/v1/',
      model: 'm',
      apiKey: key,
    ),
    onUsage: onUsage,
    retryDelay: Duration.zero,
  );

  Matcher fails(String key) =>
      throwsA(isA<ProviderException>().having((e) => e.key, 'key', key));

  test(
    'idées lues même dans un bloc de code, consommation transmise',
    () async {
      replies = [
        (
          200,
          '```json\n{"ideas":[{"title":"فكرة","hook":"شوف!","summary":"x","strategy":"humor"},{"title":" "}]}\n```',
        ),
      ];
      (int?, int?)? usage;
      final ideas = await provider(onUsage: (i, o) async => usage = (i, o))
          .ideas(_ideas);
      expect(ideas.single.title, 'فكرة');
      expect(ideas.single.strategy, Strategy.humor);
      expect(usage, (11, 7));
      expect(authorization, 'Bearer secret');
      expect(jsonEncode(bodies.single), isNot(contains('secret')));
    },
  );

  test('une seule relance sur erreur 500', () async {
    replies = [(500, ''), (200, '{"ideas":[]}')];
    expect(await provider().ideas(_ideas), isEmpty);
    expect(bodies.length, 2);

    replies = [(503, ''), (503, '')];
    await expectLater(provider().ideas(_ideas), fails('errLlmHttp'));
  });

  test('clé refusée : pas de relance, clé absente du message', () async {
    replies = [(401, '')];
    await expectLater(
      provider().ideas(_ideas),
      throwsA(
        isA<ProviderException>()
            .having((e) => e.key, 'key', 'errLlmAuth')
            .having((e) => '$e', 'texte', isNot(contains('secret'))),
      ),
    );
    expect(bodies.length, 1);
  });

  test('réponse illisible, configuration absente, HTTP non sûr', () async {
    replies = [(200, 'désolé')];
    await expectLater(provider().ideas(_ideas), fails('errLlmFormat'));
    await expectLater(provider(key: '').ideas(_ideas), fails('errLlmMissing'));
    await expectLater(
      provider(url: 'http://exemple.com/v1').ideas(_ideas),
      fails('errLlmInsecure'),
    );
    expect(bodies.length, 1);
  });

  test('serveur injoignable', () async {
    final port = server.port;
    await server.close(force: true);
    await expectLater(
      provider(url: 'http://127.0.0.1:$port/v1').ideas(_ideas),
      fails('errNetwork'),
    );
  });

  test('scénario : durées bornées, champs manquants tolérés', () async {
    replies = [
      (
        200,
        '{"altTitles":["a"],"hashtags":["#x","#y"],"scenes":[{"seconds":"3","caption":"c"},{"seconds":900}]}',
      ),
    ];
    final s = await provider().script(
      const ScriptRequest(
        title: 't',
        hook: 'h',
        summary: '',
        topic: '',
        strategy: Strategy.humor,
        language: 'fr',
        durationSec: 30,
      ),
    );
    expect(s.scenes.map((e) => e.durationMs), [3000, 60000]);
    expect(s.hashtags, '#x #y');
  });
}
