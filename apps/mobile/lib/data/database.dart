import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'seed_categories.dart';

part 'database.g.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Colonnes communes à toutes les tables métier.
mixin Common on Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

/// Une catégorie sans [parentId] est un domaine, sinon une sous-catégorie.
@DataClassName('Category')
@TableIndex(name: 'categories_parent', columns: {#parentId})
class Categories extends Table with Common {
  TextColumn get parentId => text().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get nameFr => text().withLength(min: 1, max: 120)();
  TextColumn get nameAr => text().withDefault(const Constant(''))();
  TextColumn get nameEn => text().withDefault(const Constant(''))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get custom => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer().withDefault(const Constant(0))();
}

@DataClassName('Idea')
@TableIndex(name: 'ideas_created', columns: {#createdAt})
class Ideas extends Table with Common {
  TextColumn get categoryId => text().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  TextColumn get hook => text()();
  TextColumn get summary => text()();
  TextColumn get topic => text().withDefault(const Constant(''))();
  TextColumn get strategy => text()();
  TextColumn get language => text()();
  TextColumn get country => text()();
  TextColumn get audience => text()();
  IntColumn get durationSec => integer().withDefault(const Constant(30))();

  /// 'manual', 'template' (hors ligne) ou 'llm' (fournisseur distant).
  TextColumn get origin => text()();
  RealColumn get score => real().withDefault(const Constant(0))();

  /// Détail du score : critère -> {value, reason}, en JSON.
  TextColumn get scoreJson => text().withDefault(const Constant('{}'))();
  TextColumn get risksJson => text().withDefault(const Constant('[]'))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
}

@DataClassName('Project')
@TableIndex(name: 'projects_updated', columns: {#updatedAt})
class Projects extends Table with Common {
  TextColumn get categoryId => text().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get ideaId =>
      text().nullable().references(Ideas, #id, onDelete: KeyAction.setNull)();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  TextColumn get altTitlesJson => text().withDefault(const Constant('[]'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get hashtags => text().withDefault(const Constant(''))();
  TextColumn get language => text().withDefault(const Constant('tn'))();
  TextColumn get status => text().withDefault(const Constant('draft'))();

  /// Réglages de montage (format, fps, style de sous-titres, musique), en JSON.
  TextColumn get montageJson => text().withDefault(const Constant('{}'))();
}

@DataClassName('MediaAsset')
@TableIndex(name: 'media_kind', columns: {#kind})
class MediaAssets extends Table with Common {
  /// image, video ou audio.
  TextColumn get kind => text()();
  TextColumn get path => text()();
  TextColumn get name => text()();
  TextColumn get mime => text()();
  IntColumn get bytes => integer()();

  /// import, recording, tts ou illustration.
  TextColumn get source => text()();
  TextColumn get license => text().withDefault(const Constant(''))();
}

@DataClassName('Scene')
@TableIndex(name: 'scenes_project', columns: {#projectId, #position})
class Scenes extends Table with Common {
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get durationMs => integer().withDefault(const Constant(5000))();
  TextColumn get narration => text().withDefault(const Constant(''))();
  TextColumn get caption => text().withDefault(const Constant(''))();

  /// Deuxième langue, facultative.
  TextColumn get caption2 => text().withDefault(const Constant(''))();
  TextColumn get visualId => text().nullable().references(
    MediaAssets,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get voiceId => text().nullable().references(
    MediaAssets,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Cadre, lumière, prompts : voir SceneDirection.
  TextColumn get directionJson => text().withDefault(const Constant('{}'))();

  /// Zoom, transition, couleurs, coupe : voir SceneEdit.
  TextColumn get editJson => text().withDefault(const Constant('{}'))();
}

@DataClassName('RenderJob')
@TableIndex(name: 'jobs_project', columns: {#projectId, #createdAt})
class RenderJobs extends Table with Common {
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();

  /// running, done, failed, cancelled ou interrupted.
  TextColumn get status => text()();
  BoolColumn get preview => boolean().withDefault(const Constant(false))();
  RealColumn get progress => real().withDefault(const Constant(0))();
  TextColumn get outputPath => text().nullable()();
  IntColumn get outputBytes => integer().nullable()();
  TextColumn get sha256 => text().nullable()();
  TextColumn get error => text().nullable()();
}

@DataClassName('QualityReport')
class QualityReports extends Table with Common {
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();
  RealColumn get score => real()();
  TextColumn get findingsJson => text()();
}

/// Appels à un fournisseur distant. Le coût est une estimation de l'utilisateur.
@DataClassName('CostEntry')
class CostEntries extends Table with Common {
  TextColumn get provider => text()();
  TextColumn get operation => text()();
  IntColumn get inputTokens => integer().nullable()();
  IntColumn get outputTokens => integer().nullable()();
  RealColumn get estimatedCost => real().withDefault(const Constant(0))();
  TextColumn get currency => text().withDefault(const Constant('USD'))();
}

@DataClassName('AuditLog')
class AuditLogs extends Table with Common {
  TextColumn get event => text()();
  TextColumn get detail => text().withDefault(const Constant(''))();
}

@DriftDatabase(
  tables: [
    Settings,
    Categories,
    Ideas,
    Projects,
    MediaAssets,
    Scenes,
    RenderJobs,
    QualityReports,
    CostEntries,
    AuditLogs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'viral_factory',
              native: const DriftNativeOptions(
                databaseDirectory: getApplicationSupportDirectory,
              ),
            ),
      );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedCategories();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // Un rendu encore « running » au démarrage a été coupé avec l'application.
      await (update(renderJobs)..where((j) => j.status.equals('running')))
          .write(const RenderJobsCompanion(status: Value('interrupted')));
    },
  );

  Future<void> _seedCategories() => batch((b) {
    var position = 0;
    String? parent;
    for (final line in seedCategories.trim().split('\n')) {
      final isGroup = line.startsWith('#');
      final parts = line.replaceFirst('#', '').split('|');
      final id = newId();
      if (isGroup) parent = id;
      b.insert(
        categories,
        CategoriesCompanion.insert(
          id: Value(id),
          parentId: Value(isGroup ? null : parent),
          nameFr: parts[0].trim(),
          nameAr: Value(parts[1].trim()),
          nameEn: Value(parts[2].trim()),
          position: Value(position++),
        ),
      );
    }
  });

  // Réglages -----------------------------------------------------------------

  Stream<Map<String, String>> watchSettings() =>
      select(settings)
          .watch()
          .map((rows) => {for (final r in rows) r.key: r.value});

  Future<void> putSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  // Catégories ---------------------------------------------------------------

  Stream<List<Category>> watchCategories() => (select(
    categories,
  )..orderBy([(c) => OrderingTerm.asc(c.position)])).watch();

  // Idées --------------------------------------------------------------------

  Stream<List<Idea>> watchIdeas() =>
      (select(ideas)..orderBy([
            (i) => OrderingTerm.desc(i.createdAt),
            (i) => OrderingTerm.desc(i.score),
          ]))
          .watch();

  Future<List<Idea>> allIdeas() => select(ideas).get();

  // Projets et scènes ---------------------------------------------------------

  Stream<List<Project>> watchProjects() => (select(
    projects,
  )..orderBy([(p) => OrderingTerm.desc(p.updatedAt)])).watch();

  Stream<Project?> watchProject(String id) =>
      (select(projects)..where((p) => p.id.equals(id))).watchSingleOrNull();

  Future<Project> project(String id) =>
      (select(projects)..where((p) => p.id.equals(id))).getSingle();

  SimpleSelectStatement<$ScenesTable, Scene> _scenesOf(String projectId) =>
      select(scenes)
        ..where((s) => s.projectId.equals(projectId))
        ..orderBy([(s) => OrderingTerm.asc(s.position)]);

  Stream<List<Scene>> watchScenes(String projectId) =>
      _scenesOf(projectId).watch();

  Future<List<Scene>> scenesOf(String projectId) => _scenesOf(projectId).get();

  Future<void> updateProject(String id, ProjectsCompanion values) =>
      (update(projects)..where((p) => p.id.equals(id))).write(
        values.copyWith(updatedAt: Value(DateTime.now())),
      );

  Future<void> updateScene(Scene scene, ScenesCompanion values) =>
      transaction(() async {
        await (update(scenes)..where((s) => s.id.equals(scene.id))).write(
          values.copyWith(updatedAt: Value(DateTime.now())),
        );
        await updateProject(scene.projectId, const ProjectsCompanion());
      });

  Future<void> addScene(String projectId) => transaction(() async {
    final existing = await scenesOf(projectId);
    await into(scenes).insert(
      ScenesCompanion.insert(projectId: projectId, position: existing.length),
    );
    await updateProject(projectId, const ProjectsCompanion());
  });

  Future<void> deleteScene(Scene scene) => transaction(() async {
    await (delete(scenes)..where((s) => s.id.equals(scene.id))).go();
    await _renumber(scene.projectId, await scenesOf(scene.projectId));
  });

  Future<void> moveScene(String projectId, int from, int to) =>
      transaction(() async {
        final list = await scenesOf(projectId);
        list.insert(to, list.removeAt(from));
        await _renumber(projectId, list);
      });

  Future<void> _renumber(String projectId, List<Scene> list) async {
    for (final (i, s) in list.indexed) {
      await (update(scenes)..where((t) => t.id.equals(s.id))).write(
        ScenesCompanion(position: Value(i)),
      );
    }
    await updateProject(projectId, const ProjectsCompanion());
  }

  /// Crée le projet et ses scènes d'un seul bloc.
  Future<String> createProject(
    ProjectsCompanion project,
    List<ScenesCompanion> sceneList,
  ) => transaction(() async {
    final row = await into(projects).insertReturning(project);
    for (final (i, s) in sceneList.indexed) {
      await into(scenes)
          .insert(s.copyWith(projectId: Value(row.id), position: Value(i)));
    }
    return row.id;
  });

  // Médias -------------------------------------------------------------------

  Stream<List<MediaAsset>> watchMedia() => (select(
    mediaAssets,
  )..orderBy([(m) => OrderingTerm.desc(m.createdAt)])).watch();

  Future<Map<String, MediaAsset>> mediaById(Iterable<String> ids) async {
    final rows = await (select(
      mediaAssets,
    )..where((m) => m.id.isIn(ids))).get();
    return {for (final m in rows) m.id: m};
  }

  // Rendus -------------------------------------------------------------------

  Stream<List<RenderJob>> watchJobs() => (select(
    renderJobs,
  )..orderBy([(j) => OrderingTerm.desc(j.createdAt)])).watch();

  Future<void> audit(String event, [String detail = '']) => into(auditLogs)
      .insert(AuditLogsCompanion.insert(event: event, detail: Value(detail)));
}
