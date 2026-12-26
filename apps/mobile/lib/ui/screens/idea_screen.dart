import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../domain/scoring.dart';
import '../../providers/content_provider.dart';
import '../widgets/common.dart';
import '../widgets/llm_confirm.dart';

class IdeaScreen extends ConsumerStatefulWidget {
  const IdeaScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<IdeaScreen> createState() => _IdeaScreenState();
}

class _IdeaScreenState extends ConsumerState<IdeaScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final idea = ref
        .watch(ideasProvider)
        .value
        ?.where((i) => i.id == widget.id)
        .firstOrNull;
    if (idea == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(Icons.search_off, context.tr('noResult')),
      );
    }

    Future<void> create(ContentProvider provider) async {
      setState(() => _busy = true);
      final id = await guard(
        context,
        () => ref.read(studioProvider).createFromIdea(idea, provider),
      );
      if (!context.mounted) return;
      setState(() => _busy = false);
      if (id != null) context.pushReplacement('/project/$id');
    }

    final items = (jsonDecode(idea.scoreJson) as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, ScoreItem.fromJson(v as Map<String, dynamic>)),
    );
    final risks = (jsonDecode(idea.risksJson) as List).cast<String>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('idea')),
        actions: [
          IconButton(
            tooltip: context.tr('delete'),
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final db = ref.read(databaseProvider);
              await (db.delete(
                db.ideas,
              )..where((i) => i.id.equals(idea.id))).go();
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: pagePadding,
        children: [
          ContentText(
            idea.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          gap,
          if (idea.hook.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.bolt),
                title: ContentText(idea.hook),
                subtitle: Text(context.tr('hook')),
              ),
            ),
          gap,
          ContentText(idea.summary),
          gap,
          FilledButton.icon(
            key: const Key('createScript'),
            onPressed: _busy ? null : () => create(templateProvider),
            icon: const Icon(Icons.description),
            label: Text(context.tr('scriptOffline')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final provider = await confirmLlm(context, ref);
                    if (provider != null) await create(provider);
                  },
            icon: const Icon(Icons.auto_awesome),
            label: Text(context.tr('scriptAi')),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          SectionTitle('${context.tr('score')} : ${idea.score.round()} / 100'),
          for (final e in items.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.tr('score_${e.key}')} : ${(e.value.value * 100).round()} %',
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(value: e.value.value),
                  Text(
                    context.trReason(e.value.reason),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          Text(
            context.tr('scoreDisclaimer'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (risks.isNotEmpty) ...[
            SectionTitle(context.tr('risks')),
            for (final r in risks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.warning_amber),
                title: Text(context.tr(r)),
              ),
          ],
        ],
      ),
    );
  }
}
