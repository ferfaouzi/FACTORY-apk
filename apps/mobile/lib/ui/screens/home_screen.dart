import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../widgets/common.dart';
import 'projects_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider).value ?? const [];
    final ideas = ref.watch(ideasProvider).value ?? const [];
    final jobs = ref.watch(jobsProvider).value ?? const [];
    final videos = jobs.where((j) => j.status == 'done' && !j.preview).toList();
    final online = ref.watch(onlineProvider);
    final llm = ref.watch(llmConfigProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Viral Factory AI', textDirection: TextDirection.ltr),
        actions: [
          IconButton(
            tooltip: context.tr('settings'),
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(onlineProvider.future),
        child: ListView(
          padding: pagePadding,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [scheme.primaryContainer, scheme.tertiaryContainer],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('heroTitle'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    gap,
                    FilledButton.icon(
                      key: const Key('createVideo'),
                      onPressed: () => createProjectDialog(context, ref),
                      icon: const Icon(Icons.add),
                      label: Text(context.tr('createVideo')),
                    ),
                  ],
                ),
              ),
            ),
            gap,
            Row(
              children: [
                _Stat('${projects.length}', context.tr('navProjects')),
                const SizedBox(width: 10),
                _Stat('${videos.length}', context.tr('statVideos')),
                const SizedBox(width: 10),
                _Stat('${ideas.length}', context.tr('navIdeas')),
              ],
            ),
            SectionTitle(context.tr('quickActions')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (icon, key, go)
                    in <(IconData, String, VoidCallback)>[
                      (
                        Icons.lightbulb,
                        'generateIdeas',
                        () => context.go('/ideas'),
                      ),
                      (
                        Icons.category,
                        'categories',
                        () => context.push('/categories'),
                      ),
                      (
                        Icons.add_photo_alternate,
                        'importMedia',
                        () => context.go('/library'),
                      ),
                      (
                        Icons.download_done,
                        'exports',
                        () => context.push('/exports'),
                      ),
                    ])
                  ActionChip(
                    avatar: Icon(icon, size: 18),
                    label: Text(context.tr(key)),
                    onPressed: go,
                  ),
              ],
            ),
            SectionTitle(context.tr('serviceStatus')),
            Card(
              child: Column(
                children: [
                  StatusRow(
                    label: context.tr('statusLocal'),
                    state: context.tr('available'),
                    color: Colors.green,
                  ),
                  StatusRow(
                    label: context.tr('statusInternet'),
                    state: online.when(
                      data: (s) => context.tr(s.name),
                      error: (_, _) => context.tr('offline'),
                      loading: () => context.tr('checking'),
                    ),
                    color: online.value == LinkState.online
                        ? Colors.green
                        : Colors.grey,
                  ),
                  StatusRow(
                    label: context.tr('statusLlm'),
                    state: context.tr(
                      llm.ready ? 'configured' : 'notConfigured',
                    ),
                    color: llm.ready ? Colors.amber : Colors.grey,
                  ),
                  StatusRow(
                    label: context.tr('statusBackend'),
                    state: context.tr('notBuiltYet'),
                    color: Colors.grey,
                  ),
                  StatusRow(
                    label: 'TikTok',
                    state: context.tr('statusTiktok'),
                    color: Colors.grey,
                  ),
                ],
              ),
            ),
            SectionTitle(
              context.tr('recentProjects'),
              trailing: TextButton(
                onPressed: () => context.go('/projects'),
                child: Text(context.tr('seeAll')),
              ),
            ),
            if (projects.isEmpty)
              const ExampleCard()
            else
              for (final p in projects.take(3)) ProjectTile(p),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            Text(label, textAlign: TextAlign.center, maxLines: 1),
          ],
        ),
      ),
    ),
  );
}

class StatusRow extends StatelessWidget {
  const StatusRow({
    super.key,
    required this.label,
    required this.state,
    required this.color,
  });
  final String label;
  final String state;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    child: Row(
      children: [
        Icon(Icons.circle, size: 12, color: color),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            state,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}
