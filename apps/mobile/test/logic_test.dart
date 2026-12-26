import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viral_factory/core/strings.dart';
import 'package:viral_factory/data/database.dart';
import 'package:viral_factory/data/media_service.dart';
import 'package:viral_factory/data/studio.dart';
import 'package:viral_factory/domain/drafts.dart';
import 'package:viral_factory/domain/idea_templates.dart';
import 'package:viral_factory/domain/quality.dart';
import 'package:viral_factory/domain/scene_models.dart';
import 'package:viral_factory/domain/scoring.dart';
import 'package:viral_factory/domain/subtitles.dart';
import 'package:viral_factory/domain/text_tools.dart';
import 'package:viral_factory/providers/template_provider.dart';
import 'package:viral_factory/render/illustrations.dart';
import 'package:viral_factory/render/synth.dart';
import 'package:viral_factory/ui/theme.dart';

import 'helpers.dart';

IdeaRequest request({int count = 10, String language = 'tn'}) => IdeaRequest(
  topic: 'الماكينة',
  categoryName: '',
  language: language,
  country: 'Tunisie',
  audience: '',
  durationSec: 30,
  count: count,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('traductions', () {
    test('chaque clé citée dans le code existe', () {
      final sources = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart') && !f.path.contains('strings'))
          .map((f) => f.readAsStringSync())
          .join('\n');
      final used = {
        for (final pattern in [
          RegExp(r"\btr\(\s*'(\w+)'"),
          RegExp(r"toast\(\s*context,\s*'(\w+)'"),
          RegExp(r"Exception\(\s*'(err\w+)'"),
          RegExp(r"Level\.\w+,\s*'(q\w+)'"),
          RegExp(r"'(reason\w+|risk[A-Z]\w+|mod[A-Z]\w+|tab[A-Z]\w+)[|']"),
        ])
          for (final m in pattern.allMatches(sources)) m.group(1)!,
        for (final s in Strategy.values) 'strategy_${s.name}',
        for (final s in Motion.values) 'motion_${s.name}',
        for (final s in SceneTransition.values) 'transition_${s.name}',
        for (final s in CaptionPosition.values) 'position_${s.name}',
        for (final s in MusicBed.values) 'music_${s.name}',
        for (final s in Illustration.values) 'art_${s.name}',
        for (final s in AppTheme.values) 'theme_${s.name}',
        for (final s in soundEffects) 'sfx_$s',
        for (final s in defaultWeights.keys) 'score_$s',
        for (final s in SceneDirection.fields)
          if (s != 'sfx') 'dir_$s',
        for (var i = 1; i <= 7; i++) ...['help${i}Title', 'help${i}Body'],
      };
      expect(used.length, greaterThan(200));
      expect(used.where((k) => !strings.containsKey(k)), isEmpty);
    });

    test('aucune traduction vide et mêmes variables partout', () {
      strings.forEach((key, r) {
        for (final text in [r.$1, r.$2, r.$3, r.$4 ?? r.$3]) {
          expect(text.trim(), isNotEmpty, reason: key);
          expect(text.contains('{x}'), r.$1.contains('{x}'), reason: key);
        }
      });
    });
  });

  group('texte', () {
    test('sens de lecture d\'après la première lettre', () {
      expect(isRtl('😂 كي يقولك'), isTrue);
      expect(isRtl('123 bonjour'), isFalse);
    });
    test('normalisation arabe et française', () {
      expect(normalize('الآلَةُ'), normalize('الاله'));
      expect(normalize('Électricité !'), 'electricite');
    });
    test('similarité', () {
      expect(similarity('une panne simple', 'une panne simple'), 1);
      expect(similarity('panne machine', 'recette couscous'), 0);
    });
  });

  group('idées', () {
    for (final language in ideaTemplates.keys) {
      test('100 idées distinctes en $language', () async {
        final ideas = await const TemplateProvider().ideas(
          request(count: 100, language: language),
        );
        expect(ideas.length, 100);
        expect(ideas.map((i) => normalize(i.title)).toSet().length, 100);
        expect(ideas.any((i) => i.title.contains('{')), isFalse);
      });
    }

    test('les idées déjà créées ne reviennent pas', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final studio = Studio(db, MediaService(db, Directory.systemTemp));
      await studio.generateIdeas(const TemplateProvider(), request());
      await studio.generateIdeas(const TemplateProvider(), request());
      final titles = [for (final i in await db.allIdeas()) normalize(i.title)];
      expect(titles.length, 20);
      expect(titles.toSet().length, 20);
    });

    test('durées de scénario exactes, accroche de 3 s', () async {
      for (final seconds in [10, 15, 30, 45, 60, 90, 180]) {
        final script = await const TemplateProvider().script(
          ScriptRequest(
            title: 't',
            hook: 'h',
            summary: 's',
            topic: 'x',
            strategy: Strategy.learning,
            language: 'fr',
            durationSec: seconds,
          ),
        );
        expect(
          script.scenes.fold(0, (t, s) => t + s.durationMs),
          seconds * 1000,
        );
        expect(script.scenes.first.durationMs, 3000);
        expect(script.altTitles.length, 5);
      }
    });
  });

  group('score', () {
    IdeaScore score({
      String hook = 'Court !',
      List<String> existing = const [],
      Map<String, double> weights = defaultWeights,
    }) => scoreIdea(
      title: 'panne machine',
      hook: hook,
      summary: 'Une panne de machine expliquée.',
      topic: 'machine',
      categoryName: '',
      strategy: Strategy.humor,
      durationSec: 30,
      existing: existing,
      weights: weights,
    );

    test('entre 0 et 100, avec une raison par critère', () {
      final s = score();
      expect(s.total, inInclusiveRange(0, 100));
      expect(s.items.keys, defaultWeights.keys);
      expect(
        s.items.values.every(
          (i) => strings.containsKey(i.reason.split('|').first),
        ),
        isTrue,
      );
    });
    test('accroche longue ou idée déjà vue : score plus bas', () {
      expect(
        score(hook: List.filled(20, 'mot').join(' ')).total,
        lessThan(score().total),
      );
      expect(score(existing: ['panne machine']).total, lessThan(score().total));
    });
    test('poids modifiables, y compris tous à zéro', () {
      expect(score(weights: {'emotion': 10}).total, closeTo(80, 0.01));
      expect(score(weights: {}).total, 0);
    });
    test('risques de conformité', () {
      expect(complianceRisks('Conseils santé'), contains('riskHealth'));
      expect(complianceRisks('أخبار اليوم'), contains('riskNews'));
      expect(complianceRisks('Cuisine'), isEmpty);
    });
  });

  test('formats reconnus par leur contenu, pas par leur nom', () {
    Uint8List b(List<int> v) => Uint8List.fromList(v);
    expect(sniffMedia(b([0x89, 0x50, 0x4E, 0x47]))!.kind, 'image');
    expect(
      sniffMedia(b([0, 0, 0, 24, ...'ftypisom'.codeUnits]))!.kind,
      'video',
    );
    expect(
      sniffMedia(b([0, 0, 0, 24, ...'ftypM4A '.codeUnits]))!.kind,
      'audio',
    );
    expect(sniffMedia(synthEffect('pop'))!.mime, 'audio/wav');
    expect(sniffMedia(b('<html>'.codeUnits)), isNull);
    expect(sniffMedia(b([])), isNull);
  });

  test('import refusé : fichier vide ou déguisé', () async {
    final db = memoryDatabase();
    final dir = await Directory.systemTemp.createTemp('vf');
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    final media = MediaService(db, Directory('${dir.path}/media'));
    final file = File('${dir.path}/photo.png')..writeAsStringSync('');
    await expectLater(media.import(file.path), throwsA(isA<MediaException>()));
    file.writeAsStringSync('#!/bin/sh');
    await expectLater(media.import(file.path), throwsA(isA<MediaException>()));
  });

  group('base SQLite', () {
    test('catégories installées, avec leurs trois noms', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final all = await db.watchCategories().first;
      expect(all.where((c) => c.parentId == null).length, 8);
      expect(all.length, greaterThan(130));
      expect(
        all.every((c) => c.nameAr.isNotEmpty && c.nameEn.isNotEmpty),
        isTrue,
      );
    });

    test(
      'les données restent après fermeture, un rendu coupé est signalé',
      () async {
        final dir = await Directory.systemTemp.createTemp('vf');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/db.sqlite');
        var db = AppDatabase(NativeDatabase(file));
        const title = 'كي يقولك المسؤول 😂';
        final id = await Studio(db, MediaService(db, dir)).createEmpty(title);
        await db
            .into(db.renderJobs)
            .insert(
              RenderJobsCompanion.insert(projectId: id, status: 'running'),
            );
        await db.close();
        db = AppDatabase(NativeDatabase(file));
        expect((await db.project(id)).title, title);
        expect((await db.scenesOf(id)).length, 1);
        expect((await db.watchJobs().first).single.status, 'interrupted');
        await db.close();
      },
    );

    test('réordonner, supprimer une scène, puis le projet entier', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final studio = Studio(db, MediaService(db, Directory.systemTemp));
      final id = await studio.createEmpty('test');
      await db.addScene(id);
      await db.addScene(id);
      final before = await db.scenesOf(id);
      await db.moveScene(id, 0, 2);
      var after = await db.scenesOf(id);
      expect(after.last.id, before.first.id);
      await db.deleteScene(after.first);
      after = await db.scenesOf(id);
      expect(after.map((s) => s.position), [0, 1]);
      await studio.deleteProject(await db.project(id));
      expect(await db.select(db.scenes).get(), isEmpty);
    });

    test('régénérer une scène ne touche pas les autres', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final studio = Studio(db, MediaService(db, Directory.systemTemp));
      final ideas = await studio.generateIdeas(
        const TemplateProvider(),
        request(count: 1),
      );
      final id = await studio.createFromIdea(
        ideas.single,
        const TemplateProvider(),
      );
      final before = await db.scenesOf(id);
      await studio.regenerateScene(
        await db.project(id),
        before[1],
        const TemplateProvider(),
      );
      final after = await db.scenesOf(id);
      expect(after[1].caption, isNot(before[1].caption));
      expect(after[0], before[0]);
      expect(after[2], before[2]);
    });
  });

  test('SRT et VTT : horodatage, arabe et deuxième langue', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final id = await db.createProject(ProjectsCompanion.insert(title: 't'), [
      const ScenesCompanion(
        durationMs: Value(3500),
        caption: Value('المشكلة بسيطة'),
        caption2: Value('Un petit problème'),
      ),
      const ScenesCompanion(durationMs: Value(1000)),
      const ScenesCompanion(durationMs: Value(61000), caption: Value('Fin')),
    ]);
    final scenes = await db.scenesOf(id);
    expect(
      toSrt(scenes),
      '1\n00:00:00,000 --> 00:00:03,500\nالمشكلة بسيطة\nUn petit problème\n\n'
      '2\n00:00:04,500 --> 00:01:05,500\nFin\n',
    );
    expect(
      toVtt(scenes),
      startsWith('WEBVTT\n\n00:00:00.000 --> 00:00:03.500'),
    );
  });

  test('contrôle qualité : crochets, accroche longue, scène vide', () async {
    await loadCairo();
    final db = memoryDatabase();
    addTearDown(db.close);
    final id = await db.createProject(ProjectsCompanion.insert(title: 't'), [
      ScenesCompanion(
        durationMs: const Value(9000),
        caption: Value('[à compléter] ${'mot ' * 150}'),
      ),
    ]);
    final r = analyzeProject(
      project: await db.project(id),
      scenes: await db.scenesOf(id),
      media: const {},
    );
    expect(
      r.findings.map((f) => f.key),
      containsAll([
        'qHookLong',
        'qPlaceholder',
        'qOverflow',
        'qNoVisual',
        'qNoVoice',
        'qNotRendered',
        'qNoDescription',
      ]),
    );
    expect(r.score, lessThan(60));
    expect(jsonDecode(r.encode()), isList);
  });
}
