import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../domain/drafts.dart';
import '../../domain/idea_templates.dart';
import '../../providers/content_provider.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';
import '../widgets/llm_confirm.dart';

const durations = [10, 15, 30, 45, 60, 90, 180];

class IdeasScreen extends ConsumerStatefulWidget {
  const IdeasScreen({super.key});

  @override
  ConsumerState<IdeasScreen> createState() => _IdeasScreenState();
}

class _IdeasScreenState extends ConsumerState<IdeasScreen> {
  final _topic = TextEditingController();
  final _audience = TextEditingController();
  final _country = TextEditingController(text: 'Tunisie');
  final _strategies = <Strategy>{};
  String? _categoryId;
  String? _language;
  int _duration = 30;
  double _count = 5;
  bool _busy = false;
  bool _favorites = false;

  @override
  void dispose() {
    _topic.dispose();
    _audience.dispose();
    _country.dispose();
    super.dispose();
  }

  String get _lang => _language ?? context.language.code;

  IdeaRequest _request() {
    final categories = ref.read(categoriesProvider).value ?? const <Category>[];
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    return IdeaRequest(
      topic: _topic.text.trim(),
      categoryName: category == null ? '' : categoryNameIn(_lang, category),
      language: _lang,
      country: _country.text.trim(),
      audience: _audience.text.trim(),
      durationSec: _duration,
      count: _count.round(),
      strategies: _strategies,
    );
  }

  bool get _hasSubject => _topic.text.trim().isNotEmpty || _categoryId != null;

  Future<void> _generate(ContentProvider provider) async {
    setState(() => _busy = true);
    final request = _request();
    final settings = ref.read(settingsProvider).value ?? const {};
    final ideas = await guard(
      context,
      () => ref
          .read(studioProvider)
          .generateIdeas(
            provider,
            request,
            categoryId: _categoryId,
            weights: settings.weights,
          ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ideas == null) return;
    if (ideas.length < request.count) {
      toast(context, 'ideasFewer', ideas.length);
    } else {
      toast(context, 'ideasDone', ideas.length);
    }
  }

  Future<void> _manual() async {
    final title = TextEditingController(), hook = TextEditingController();
    final summary = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(context.tr('ideaManual')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (c, key) in [
                  (title, 'videoTitle'),
                  (hook, 'hook'),
                  (summary, 'summary'),
                ]) ...[
                  TextField(
                    key: Key('manual_$key'),
                    controller: c,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(labelText: context.tr(key)),
                    onChanged: (_) => setState(() {}),
                  ),
                  gap,
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.tr('cancel')),
            ),
            FilledButton(
              key: const Key('saveManual'),
              onPressed: title.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(context.tr('save')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final settings = ref.read(settingsProvider).value ?? const {};
    await guard(
      context,
      () => ref
          .read(studioProvider)
          .addManualIdea(
            IdeaDraft(
              title: title.text.trim(),
              hook: hook.text.trim(),
              summary: summary.text.trim(),
              strategy: _strategies.firstOrNull ?? Strategy.storytelling,
            ),
            _request(),
            categoryId: _categoryId,
            weights: settings.weights,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ideas = ref.watch(ideasProvider).value ?? const <Idea>[];
    final shown = _favorites ? ideas.where((i) => i.favorite).toList() : ideas;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('navIdeas')),
        actions: [
          IconButton(
            tooltip: context.tr('favorites'),
            isSelected: _favorites,
            onPressed: () => setState(() => _favorites = !_favorites),
            icon: const Icon(Icons.star_border),
            selectedIcon: const Icon(Icons.star),
          ),
          IconButton(
            key: const Key('addManual'),
            tooltip: context.tr('ideaManual'),
            onPressed: _manual,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: pagePadding.copyWith(bottom: 0),
            sliver: SliverList.list(
              children: [
                TextField(
                  key: const Key('topic'),
                  controller: _topic,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.tr('topic'),
                    hintText: context.tr('topicHint'),
                  ),
                ),
                gap,
                CategoryPicker(
                  selected: _categoryId,
                  onChanged: (id) => setState(() => _categoryId = id),
                ),
                gap,
                Text(context.tr('videoLanguage')),
                Choices(
                  values: AppLanguage.values,
                  selected: AppLanguage.byCode(_lang),
                  label: (l) => l.label,
                  onSelected: (l) => setState(() => _language = l.code),
                ),
                gap,
                Text(context.tr('duration')),
                Choices(
                  values: durations,
                  selected: _duration,
                  label: (d) => d < 180 ? '$d s' : '${d ~/ 60} min',
                  onSelected: (d) => setState(() => _duration = d),
                ),
                LabeledSlider(
                  label: context.tr('ideaCount'),
                  value: _count,
                  min: 1,
                  max: 100,
                  divisions: 99,
                  format: (v) => '${v.round()}',
                  onChanged: (v) => setState(() => _count = v),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(context.tr('moreOptions')),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final s in Strategy.values)
                          FilterChip(
                            label: Text(context.tr('strategy_${s.name}')),
                            selected: _strategies.contains(s),
                            onSelected: (on) => setState(
                              () => on
                                  ? _strategies.add(s)
                                  : _strategies.remove(s),
                            ),
                          ),
                      ],
                    ),
                    gap,
                    TextField(
                      controller: _country,
                      decoration: InputDecoration(
                        labelText: context.tr('country'),
                      ),
                    ),
                    gap,
                    TextField(
                      controller: _audience,
                      decoration: InputDecoration(
                        labelText: context.tr('audience'),
                      ),
                    ),
                    gap,
                  ],
                ),
                if (!_hasSubject)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(context.tr('needSubject')),
                  ),
                FilledButton.icon(
                  key: const Key('generateOffline'),
                  onPressed: _busy || !_hasSubject
                      ? null
                      : () => _generate(templateProvider),
                  icon: const Icon(Icons.offline_bolt),
                  label: Text(context.tr('generateOffline')),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy || !_hasSubject
                      ? null
                      : () async {
                          final provider = await confirmLlm(context, ref);
                          if (provider != null) await _generate(provider);
                        },
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(context.tr('generateAi')),
                ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(),
                  ),
                gap,
                Text(
                  context.tr('scoreDisclaimer'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                SectionTitle('${context.tr('navIdeas')} (${shown.length})'),
                if (shown.isEmpty) Text(context.tr('noIdeas')),
              ],
            ),
          ),
          SliverPadding(
            padding: pagePadding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) => _IdeaTile(shown[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdeaTile extends ConsumerWidget {
  const _IdeaTile(this.idea);
  final Idea idea;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(child: Text(idea.score.round().toString())),
          title: ContentText(idea.title, maxLines: 3),
          subtitle: Text(
            '${context.tr('strategy_${idea.strategy}')} · '
            '${idea.durationSec} s · ${context.tr('origin_${idea.origin}')}',
          ),
          onTap: () => context.push('/idea/${idea.id}'),
          trailing: IconButton(
            tooltip: context.tr('favorites'),
            icon: Icon(idea.favorite ? Icons.star : Icons.star_border),
            onPressed: () =>
                (db.update(db.ideas)..where((i) => i.id.equals(idea.id))).write(
                  IdeasCompanion(favorite: Value(!idea.favorite)),
                ),
          ),
        ),
      ),
    );
  }
}
