import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../widgets/common.dart';

/// Vidéos exportées et historique des rendus, échecs compris.
class ExportsScreen extends ConsumerWidget {
  const ExportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider).value ?? const <RenderJob>[];
    final projects = {
      for (final p in ref.watch(projectsProvider).value ?? const <Project>[])
        p.id: p,
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('exports'))),
      body: jobs.isEmpty
          ? EmptyState(Icons.movie_outlined, context.tr('noExports'))
          : ListView(
              padding: pagePadding,
              children: [
                for (final j in jobs)
                  JobTile(j, title: projects[j.projectId]?.title ?? ''),
              ],
            ),
    );
  }
}

class JobTile extends ConsumerWidget {
  const JobTile(this.job, {super.key, required this.title});
  final RenderJob job;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = job.status == 'done';
    final l = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Column(
          children: [
            ListTile(
              leading: Icon(
                done ? Icons.play_circle : Icons.info_outline,
                size: 36,
              ),
              title: ContentText(title, maxLines: 2),
              subtitle: Text(
                [
                  context.tr('job_${job.status}'),
                  if (job.preview) context.tr('preview'),
                  l.formatShortDate(job.createdAt),
                  if (job.outputBytes case final b?)
                    '${(b / 1024 / 1024).toStringAsFixed(1)} Mo',
                ].join(' · '),
              ),
              onTap: done ? () => context.push('/player/${job.id}') : null,
              trailing: IconButton(
                tooltip: context.tr('delete'),
                icon: const Icon(Icons.delete_outline),
                onPressed: job.status == 'running'
                    ? null
                    : () async {
                        final yes = await confirm(
                          context,
                          title: context.tr('deleteVideo'),
                          body: context.tr('deleteVideoBody'),
                          action: context.tr('delete'),
                        );
                        if (yes) {
                          await ref.read(renderServiceProvider).deleteJob(job);
                        }
                      },
              ),
            ),
            if (job.error != null || job.sha256 != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SelectableText(
                  job.error ?? 'SHA-256 : ${job.sha256}',
                  minLines: 1,
                  maxLines: 6,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
