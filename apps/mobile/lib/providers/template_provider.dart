import '../domain/drafts.dart';
import '../domain/idea_templates.dart';
import '../domain/scene_models.dart';
import '../domain/text_tools.dart';
import 'content_provider.dart';

/// Générateur hors ligne à partir de modèles. Ce n'est pas une IA : il compose
/// des structures et laisse entre crochets ce que l'auteur doit compléter.
class TemplateProvider implements ContentProvider {
  const TemplateProvider();

  @override
  String get origin => 'template';

  @override
  Future<List<IdeaDraft>> ideas(IdeaRequest r) async {
    final templates = ideaTemplates[r.language] ?? ideaTemplates['fr']!;
    final angles = ideaAngles[r.language] ?? ideaAngles['fr']!;
    final seen = r.existingTitles.map(normalize).toSet();
    final result = <IdeaDraft>[];
    for (final angle in angles) {
      for (final t in templates) {
        if (result.length >= r.count) return result;
        if (r.strategies.isNotEmpty && !r.strategies.contains(t.strategy)) {
          continue;
        }
        String fill(String s) => s
            .replaceAll('{t}', r.subject)
            .replaceAll('{a}', angle)
            .replaceAll(RegExp(' +'), ' ')
            .trim();
        final title = fill(t.title);
        if (!seen.add(normalize(title))) continue;
        result.add(
          IdeaDraft(
            title: title,
            hook: t.hook,
            summary: fill(t.summary),
            strategy: t.strategy,
          ),
        );
      }
    }
    return result;
  }

  static int sceneCount(int seconds) => switch (seconds) {
    <= 10 => 3,
    <= 15 => 4,
    <= 30 => 5,
    <= 45 => 7,
    <= 60 => 9,
    <= 90 => 12,
    _ => 20,
  };

  @override
  Future<ScriptDraft> script(ScriptRequest r) async {
    final n = sceneCount(r.durationSec);
    final lines = _middle(r);
    final closing = _closing(r);
    const hookMs = 3000;
    final each = (r.durationSec * 1000 - hookMs) ~/ (n - 1);
    final scenes = <SceneDraft>[
      _draft(r, r.hook, hookMs, 0, n),
      for (var i = 1; i < n - 1; i++)
        _draft(
          r,
          lines[(i - 1) % lines.length][(i - 1) ~/ lines.length % 2],
          each,
          i,
          n,
        ),
      _draft(
        r,
        closing.first,
        r.durationSec * 1000 - hookMs - each * (n - 2),
        n - 1,
        n,
      ),
    ];
    final others = await ideas(
      IdeaRequest(
        topic: r.topic,
        categoryName: r.topic,
        language: r.language,
        country: '',
        audience: '',
        durationSec: r.durationSec,
        count: 5,
        existingTitles: [r.title],
      ),
    );
    return ScriptDraft(
      altTitles: [for (final o in others) o.title],
      description: '${r.summary}\n${closing.first}',
      hashtags: hashtagsFor(r.topic, r.language),
      scenes: scenes,
    );
  }

  @override
  Future<SceneDraft> scene(
    ScriptRequest r,
    List<SceneDraft> all,
    int index,
  ) async {
    final options = index == all.length - 1
        ? _closing(r)
        : index == 0
        ? [
            r.hook,
            for (final t in ideaTemplates[r.language] ?? ideaTemplates['fr']!)
              if (t.strategy.family == r.strategy.family) t.hook,
          ]
        : _middle(r)[(index - 1) % _middle(r).length];
    final current = options.indexOf(all[index].caption);
    return _draft(
      r,
      options[(current + 1) % options.length],
      all[index].durationMs,
      index,
      all.length,
    );
  }

  List<List<String>> _middle(ScriptRequest r) =>
      (middleLines[r.language] ?? middleLines['fr']!)[r.strategy.family]!;

  List<String> _closing(ScriptRequest r) =>
      closingLines[r.language] ?? closingLines['fr']!;

  SceneDraft _draft(ScriptRequest r, String line, int ms, int i, int n) {
    final first = i == 0, last = i == n - 1;
    final (camera, movement) = first
        ? ('Gros plan', 'Zoom avant rapide')
        : last
        ? ('Plan rapproché face caméra', 'Fixe')
        : i.isEven
        ? ('Plan moyen', 'Panoramique lent')
        : ('Plan large', 'Zoom avant lent');
    final subject = '${r.topic}, ${r.title}';
    return SceneDraft(
      durationMs: ms,
      narration: line,
      caption: line,
      direction: SceneDirection(
        visual: subject,
        setting: r.topic,
        camera: camera,
        movement: movement,
        lighting: 'Lumière naturelle, contraste doux',
        expression: first ? 'Surprise' : 'Naturelle',
        sfx: first ? 'whoosh' : '',
        imagePrompt:
            'Vertical 9:16, $subject, ${camera.toLowerCase()}, personnages fictifs, sans texte, sans logo',
        videoPrompt:
            'Vertical 9:16, $subject, ${movement.toLowerCase()}, ${ms ~/ 1000} s, sans texte',
        audioPrompt: line,
      ),
      edit: SceneEdit(
        motion: Motion.values[1 + i % 4],
        transition: first ? SceneTransition.cut : SceneTransition.fade,
      ),
    );
  }
}

/// Hashtags tirés du sujet ; aucune popularité n'est supposée.
String hashtagsFor(String topic, String language) {
  final fromTopic = topic
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((w) => w.length > 2)
      .take(3);
  final base = switch (language) {
    'tn' => ['تونس', 'tunisie'],
    'ar' => ['فيديو_قصير'],
    'fr' => ['videocourte'],
    _ => ['shortvideo'],
  };
  return {...fromTopic, ...base}.map((w) => '#$w').join(' ');
}
