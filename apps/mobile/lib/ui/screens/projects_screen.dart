import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../domain/text_tools.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    final needle = normalize(_query);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('navProjects'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => createProjectDialog(context, ref),
        icon: const Icon(Icons.add),
        label: Text(context.tr('newProject')),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(Icons.error_outline, '$e'),
        data: (all) {
          if (all.isEmpty) {
            return ListView(
              padding: pagePadding,
              children: [
                Text(context.tr('noProjects')),
                gap,
                const ExampleCard(),
              ],
            );
          }
          final shown = all
              .where((p) => normalize(p.title).contains(needle))
              .toList();
          return ListView(
            padding: pagePadding.copyWith(bottom: 96),
            children: [
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: context.tr('search'),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              gap,
              for (final p in shown) ProjectTile(p),
              if (shown.isEmpty) Text(context.tr('noResult')),
            ],
          );
        },
      ),
    );
  }
}

class ProjectTile extends ConsumerWidget {
  const ProjectTile(this.project, {super.key});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: ListTile(
        leading: Icon(
          project.status == 'ready' ? Icons.check_circle : Icons.edit_note,
        ),
        title: ContentText(project.title, maxLines: 2),
        subtitle: Text(
          '${context.tr('project_${project.status}')} · '
          '${MaterialLocalizations.of(context).formatShortDate(project.updatedAt)}',
        ),
        onTap: () => context.push('/project/${project.id}'),
        trailing: IconButton(
          tooltip: context.tr('delete'),
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final yes = await confirm(
              context,
              title: context.tr('deleteProject'),
              body: '${project.title}\n\n${context.tr('deleteProjectBody')}',
              action: context.tr('delete'),
            );
            if (!yes || !context.mounted) return;
            await guard(
              context,
              () => ref.read(studioProvider).deleteProject(project),
            );
          },
        ),
      ),
    ),
  );
}

class ExampleCard extends ConsumerStatefulWidget {
  const ExampleCard({super.key});

  @override
  ConsumerState<ExampleCard> createState() => _ExampleCardState();
}

class _ExampleCardState extends ConsumerState<ExampleCard> {
  bool _busy = false;

  Future<void> _create() async {
    setState(() => _busy = true);
    // La carte disparaît dès que le projet existe : garder le routeur.
    final router = GoRouter.of(context);
    final id = await guard(
      context,
      ref.read(studioProvider).createTunisianExample,
    );
    if (mounted) setState(() => _busy = false);
    if (id != null) router.push('/project/$id');
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('exampleBody')),
          gap,
          OutlinedButton.icon(
            key: const Key('createExample'),
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.auto_awesome),
            label: Text(context.tr('exampleCreate')),
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}

Future<void> createProjectDialog(BuildContext context, WidgetRef ref) async {
  final title = TextEditingController();
  String? categoryId;
  final create = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(context.tr('newProject')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('projectTitle'),
                controller: title,
                autofocus: true,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: context.tr('videoTitle'),
                ),
                onChanged: (_) => setState(() {}),
              ),
              gap,
              CategoryPicker(
                selected: categoryId,
                onChanged: (id) => setState(() => categoryId = id),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('cancel')),
          ),
          FilledButton(
            key: const Key('confirmCreate'),
            onPressed: title.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: Text(context.tr('create')),
          ),
        ],
      ),
    ),
  );
  if (create != true || !context.mounted) return;
  final language = context.language.code;
  final id = await guard(
    context,
    () => ref
        .read(studioProvider)
        .createEmpty(
          title.text.trim(),
          categoryId: categoryId,
          language: language,
        ),
  );
  if (id != null && context.mounted) context.push('/project/$id');
}
