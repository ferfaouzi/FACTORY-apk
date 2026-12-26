import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viral_factory/app.dart';
import 'package:viral_factory/core/app_state.dart';
import 'package:viral_factory/core/i18n.dart';
import 'package:viral_factory/data/database.dart';
import 'package:viral_factory/data/media_service.dart';
import 'package:viral_factory/data/studio.dart';
import 'package:viral_factory/providers/template_provider.dart';
import 'package:viral_factory/render/ffmpeg_runner.dart';

import 'helpers.dart';
import 'logic_test.dart' show request;

void main() {
  late AppDatabase db;
  late Directory root;

  setUpAll(loadCairo);
  setUp(() {
    db = memoryDatabase();
    root = Directory.systemTemp.createTempSync('vf_app');
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<void> settle(WidgetTester tester) async {
    // Les flux SQLite et les animations sans fin excluent pumpAndSettle.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester tester, {String language = 'fr'}) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await db.putSetting('language', language);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          rootDirProvider.overrideWithValue(root),
          runnerProvider.overrideWithValue(ProcessRunner()),
          llmKeyProvider.overrideWith((_) async => ''),
          onlineProvider.overrideWith((_) async => LinkState.offline),
        ],
        child: const ViralFactoryApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await db.close();
    await tester.pump(const Duration(seconds: 1));
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last));

  testWidgets('créer un projet, choisir une catégorie, écrire, retrouver', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.byKey(const Key('createVideo')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('projectTitle')), 'Mon test');
    await tester.tap(find.byKey(const Key('categoryPicker')));
    await settle(tester);
    await tester.tap(find.text('Humour tunisien'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirmCreate')));
    await settle(tester);
    expect(find.text('Scénario'), findsOneWidget);
    final project = (await tester.runAsync(() => db.watchProjects().first))!;
    expect(project.single.title, 'Mon test');
    expect(project.single.categoryId, isNotNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Description').first,
      'Une description',
    );
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final saved = await tester.runAsync(() => db.project(project.single.id));
    expect(saved!.description, 'Une description');
    await stop(tester);
  });

  testWidgets('générer des idées hors ligne depuis l\'écran', (tester) async {
    await start(tester, language: 'tn');
    router(tester).go('/ideas');
    await settle(tester);
    await tester.enterText(find.byKey(const Key('topic')), 'الماكينة');
    await tester.pump();
    final button = find.byKey(const Key('generateOffline'));
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await settle(tester);
    final ideas = await tester.runAsync(db.allIdeas);
    expect(ideas!.length, 5);
    expect(ideas.every((i) => i.title.contains('الماكينة')), isTrue);
    await stop(tester);
  });

  for (final language in AppLanguage.values) {
    testWidgets('tous les écrans s\'affichent en ${language.name}', (
      tester,
    ) async {
      late String project, idea;
      await tester.runAsync(() async {
        final studio = Studio(db, MediaService(db, root));
        final ideas = await studio.generateIdeas(
          const TemplateProvider(),
          request(count: 3, language: language.code),
        );
        idea = ideas.first.id;
        project = await studio.createFromIdea(
          ideas.first,
          const TemplateProvider(),
        );
      });
      await start(tester, language: language.code);
      final direction = Directionality.of(
        tester.element(find.byType(Scaffold).last),
      );
      expect(
        direction,
        const ['ar', 'tn'].contains(language.code)
            ? TextDirection.rtl
            : TextDirection.ltr,
      );
      for (final path in [
        '/ideas',
        '/projects',
        '/library',
        '/more',
        '/categories',
        '/exports',
        '/settings',
        '/modules',
        '/help',
        '/idea/$idea',
        '/project/$project',
      ]) {
        router(tester).go(path);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: path);
        // Dérouler révèle les débordements du bas de page.
        final lists = find.byType(Scrollable).hitTestable();
        if (lists.evaluate().isNotEmpty) {
          await tester.drag(
            lists.last,
            const Offset(0, -1500),
            warnIfMissed: false,
          );
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$path (bas)');
        }
      }
      for (final icon in [
        Icons.view_carousel,
        Icons.movie_edit,
        Icons.fact_check,
      ]) {
        await tester.tap(find.byIcon(icon).first);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$icon');
      }
      await tester.tap(find.byIcon(Icons.view_carousel).first);
      await settle(tester);
      await tester.tap(find.byType(Card).first);
      await settle(tester);
      expect(find.byKey(const Key('chooseVisual')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await stop(tester);
    });
  }
}
