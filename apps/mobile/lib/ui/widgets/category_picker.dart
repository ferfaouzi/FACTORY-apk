import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../domain/text_tools.dart';

/// Nom dans la langue de l'interface, ou en français s'il n'est pas traduit.
String categoryName(BuildContext context, Category c) =>
    categoryNameIn(context.language.code, c);

String categoryNameIn(String language, Category c) {
  final name = switch (language) {
    'ar' || 'tn' => c.nameAr,
    'en' => c.nameEn,
    _ => c.nameFr,
  };
  return name.isEmpty ? c.nameFr : name;
}

class CategoryPicker extends ConsumerWidget {
  const CategoryPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(categoriesProvider).value ?? const <Category>[];
    final current = all.where((c) => c.id == selected).firstOrNull;
    return OutlinedButton.icon(
      key: const Key('categoryPicker'),
      onPressed: () async {
        final id = await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _CategorySheet(all),
        );
        if (id != null) onChanged(id);
      },
      icon: const Icon(Icons.category_outlined),
      label: Text(
        current == null
            ? context.tr('chooseCategory')
            : categoryName(context, current),
      ),
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet(this.all);
  final List<Category> all;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final needle = normalize(_query);
    // Recherche multilingue : les trois noms sont comparés.
    bool matches(Category c) =>
        needle.isEmpty ||
        normalize('${c.nameFr} ${c.nameAr} ${c.nameEn}').contains(needle);
    final groups = widget.all.where((c) => c.parentId == null && c.enabled);
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: context.tr('search'),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final g in groups) ...[
                  if (matches(g))
                    ListTile(
                      title: Text(
                        categoryName(context, g),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      onTap: () => Navigator.pop(context, g.id),
                    ),
                  for (final c in widget.all)
                    if (c.parentId == g.id && c.enabled && matches(c))
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: 32,
                          end: 16,
                        ),
                        title: Text(categoryName(context, c)),
                        onTap: () => Navigator.pop(context, c.id),
                      ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
