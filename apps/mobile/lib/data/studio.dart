import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/drafts.dart';
import '../domain/idea_templates.dart';
import '../domain/scene_models.dart';
import '../domain/scoring.dart';
import '../providers/content_provider.dart';
import '../render/illustrations.dart';
import 'database.dart';
import 'media_service.dart';

/// Passages idée → scénario → scènes, communs à tous les fournisseurs.
class Studio {
  Studio(this.db, this.media);
  final AppDatabase db;
  final MediaService media;

  Future<List<Idea>> generateIdeas(
    ContentProvider provider,
    IdeaRequest request, {
    String? categoryId,
    Map<String, double> weights = defaultWeights,
  }) async {
    final known = [for (final i in await db.allIdeas()) i.title];
    final drafts = await provider.ideas(
      IdeaRequest(
        topic: request.topic,
        categoryName: request.categoryName,
        language: request.language,
        country: request.country,
        audience: request.audience,
        durationSec: request.durationSec,
        count: request.count,
        strategies: request.strategies,
        existingTitles: known,
      ),
    );
    final result = <Idea>[];
    await db.transaction(() async {
      for (final d in drafts) {
        result.add(
          await _insertIdea(
            d,
            request,
            categoryId: categoryId,
            origin: provider.origin,
            existing: known,
            weights: weights,
          ),
        );
        known.add(d.title);
      }
    });
    result.sort((a, b) => b.score.compareTo(a.score));
    return result;
  }

  Future<Idea> addManualIdea(
    IdeaDraft draft,
    IdeaRequest request, {
    String? categoryId,
    Map<String, double> weights = defaultWeights,
  }) async => _insertIdea(
    draft,
    request,
    categoryId: categoryId,
    origin: 'manual',
    existing: [for (final i in await db.allIdeas()) i.title],
    weights: weights,
  );

  Future<Idea> _insertIdea(
    IdeaDraft d,
    IdeaRequest r, {
    required String? categoryId,
    required String origin,
    required List<String> existing,
    required Map<String, double> weights,
  }) {
    final score = scoreIdea(
      title: d.title,
      hook: d.hook,
      summary: d.summary,
      topic: r.topic,
      categoryName: r.categoryName,
      strategy: d.strategy,
      durationSec: r.durationSec,
      existing: existing,
      weights: weights,
    );
    return db
        .into(db.ideas)
        .insertReturning(
          IdeasCompanion.insert(
            categoryId: Value(categoryId),
            title: _short(d.title),
            hook: d.hook,
            summary: d.summary,
            topic: Value(r.subject),
            strategy: d.strategy.name,
            language: r.language,
            country: r.country,
            audience: r.audience,
            durationSec: Value(r.durationSec),
            origin: origin,
            score: Value(score.total),
            scoreJson: Value(jsonEncode(score.items)),
            risksJson: Value(
              jsonEncode(
                complianceRisks(
                  '${r.categoryName} ${r.topic} ${d.title} ${d.summary}',
                ),
              ),
            ),
          ),
        );
  }

  static String _short(String title) =>
      title.length <= 300 ? title : title.substring(0, 300);

  static ScriptRequest scriptRequest(Idea i) => ScriptRequest(
    title: i.title,
    hook: i.hook,
    summary: i.summary,
    topic: i.topic,
    strategy: Strategy.values.asNameMap()[i.strategy] ?? Strategy.storytelling,
    language: i.language,
    durationSec: i.durationSec,
  );

  Future<String> createFromIdea(Idea idea, ContentProvider provider) async {
    final script = await provider.script(scriptRequest(idea));
    return db.createProject(
      ProjectsCompanion.insert(
        title: idea.title,
        ideaId: Value(idea.id),
        categoryId: Value(idea.categoryId),
        language: Value(idea.language),
        altTitlesJson: Value(jsonEncode(script.altTitles)),
        description: Value(script.description),
        hashtags: Value(script.hashtags),
        montageJson: Value(
          MontageSettings(
            music: switch (scriptRequest(idea).strategy.family) {
              Family.comic => MusicBed.comic,
              Family.learn => MusicBed.motivation,
              Family.story => MusicBed.nostalgia,
            },
          ).encode(),
        ),
      ),
      [for (final s in script.scenes) _companion(s)],
    );
  }

  Future<String> createEmpty(
    String title, {
    String? categoryId,
    String language = 'tn',
  }) => db.createProject(
    ProjectsCompanion.insert(
      title: _short(title),
      categoryId: Value(categoryId),
      language: Value(language),
    ),
    [const ScenesCompanion()],
  );

  Future<void> regenerateScene(
    Project project,
    Scene scene,
    ContentProvider provider,
  ) async {
    final idea = project.ideaId == null
        ? null
        : await (db.select(
            db.ideas,
          )..where((i) => i.id.equals(project.ideaId!))).getSingleOrNull();
    final all = await db.scenesOf(project.id);
    final request = idea != null
        ? scriptRequest(idea)
        : ScriptRequest(
            title: project.title,
            hook: all.first.caption,
            summary: project.description,
            topic: project.title,
            strategy: Strategy.storytelling,
            language: project.language,
            durationSec: all.fold(0, (t, s) => t + s.durationMs) ~/ 1000,
          );
    final draft = await provider.scene(request, [
      for (final s in all)
        SceneDraft(
          durationMs: s.durationMs,
          narration: s.narration,
          caption: s.caption,
        ),
    ], scene.position);
    await db.updateScene(
      scene,
      ScenesCompanion(
        narration: Value(draft.narration),
        caption: Value(draft.caption),
        directionJson: Value(draft.direction.encode()),
        // L'ancienne voix ne correspond plus au texte.
        voiceId: const Value(null),
      ),
    );
  }

  ScenesCompanion _companion(SceneDraft s) => ScenesCompanion(
    durationMs: Value(s.durationMs),
    narration: Value(s.narration),
    caption: Value(s.caption),
    directionJson: Value(s.direction.encode()),
    editJson: Value(s.edit.encode()),
  );

  Future<void> deleteProject(Project project) async {
    await (db.delete(db.projects)..where((p) => p.id.equals(project.id))).go();
    await db.audit('project_deleted', project.id);
  }

  /// Projet de démonstration : « كي يقولك المسؤول المشكلة صغيرة ».
  Future<String> createTunisianExample() async {
    Future<ScenesCompanion> scene(
      Illustration art,
      int seconds,
      String caption, {
      String narration = '',
      String visual = '',
      String expression = '',
      String speaker = '',
      String sfx = '',
      Motion motion = Motion.zoomIn,
      SceneTransition transition = SceneTransition.fade,
    }) async {
      final asset = await media.addIllustration(art, visual);
      return ScenesCompanion(
        durationMs: Value(seconds * 1000),
        caption: Value(caption),
        narration: Value(narration.isEmpty ? caption : narration),
        visualId: Value(asset.id),
        directionJson: Value(
          SceneDirection(
            visual: visual,
            setting: 'Atelier industriel fictif',
            camera: motion == Motion.zoomIn ? 'Plan rapproché' : 'Plan moyen',
            movement: motion.name,
            lighting: 'Lumière d\'atelier',
            expression: expression,
            speaker: speaker,
            sfx: sfx,
            imagePrompt:
                'Vertical 9:16, dessin animé, $visual, personnages fictifs, sans texte',
            videoPrompt:
                'Vertical 9:16, dessin animé, $visual, $seconds s, sans texte',
            audioPrompt: narration.isEmpty ? caption : narration,
          ).encode(),
        ),
        editJson: Value(
          SceneEdit(motion: motion, transition: transition).encode(),
        ),
      );
    }

    final scenes = [
      await scene(
        Illustration.machineStopped,
        3,
        'المشكلة بسيطة برشا!',
        visual: 'Machine industrielle fictive arrêtée, gyrophare allumé',
        sfx: 'alarm',
        transition: SceneTransition.cut,
      ),
      await scene(
        Illustration.electricCabinet,
        5,
        'التقني يحل الخزانة… يا لطيف!',
        visual: 'Le technicien regarde une armoire électrique complexe',
        expression: 'Perplexe',
        sfx: 'whoosh',
        motion: Motion.panRight,
        transition: SceneTransition.slideLeft,
      ),
      await scene(
        Illustration.boss,
        7,
        'خمسة دقايق وترجع تخدم!',
        visual: 'Le responsable, sûr de lui, montre cinq doigts',
        expression: 'Très confiant',
        speaker: 'Responsable',
        sfx: 'pop',
      ),
      await scene(
        Illustration.technicianStare,
        10,
        'كي يقولك المسؤول المشكلة صغيرة، وإنت تلقى الماكينة الكلها واقفة!',
        visual: 'Le technicien fixe la caméra, blasé',
        expression: 'Regard blasé, sourcil levé',
        speaker: 'Technicien',
      ),
      await scene(
        Illustration.clock,
        5,
        'الخمسة دقايق هاذم بالتوقيت متاع شكون؟',
        visual: 'Horloge aux aiguilles déformées',
        sfx: 'buzzer',
        motion: Motion.zoomOut,
        transition: SceneTransition.circle,
      ),
    ];
    final categories = await db.select(db.categories).get();
    return db.createProject(
      ProjectsCompanion.insert(
        title: 'كي يقولك المسؤول المشكلة صغيرة 😂',
        categoryId: Value(
          categories
              .where((c) => c.nameFr == 'Humour tunisien')
              .firstOrNull
              ?.id,
        ),
        altTitlesJson: Value(
          jsonEncode([
            'خمسة دقايق متاع المسؤول',
            'المشكلة بسيطة برشا!',
            'التقني والمسؤول: شكون عندو الحق؟',
            'كي الماكينة توقف والمسؤول يفسّر',
            'الخمسة دقايق الأطول في التاريخ',
          ]),
        ),
        description: const Value(
          'كي يقولك المسؤول «خمسة دقايق وترجع تخدم»… وإنت تشوف في الخزانة!\n'
          'الخمسة دقايق عندكم في الخدمة قدّاش تدوم بالحق؟',
        ),
        hashtags: const Value('#تونس #ضحك_تونسي #خدمة #مصنع #صيانة'),
        montageJson: Value(
          const MontageSettings(
            music: MusicBed.comic,
            musicVolume: 0.3,
          ).encode(),
        ),
      ),
      scenes,
    );
  }
}
