import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    AppDatabase db, {
    Category? category,
    String? parentId,
    required int position,
  }) async {
    final names = [
      TextEditingController(text: category?.nameFr),
      TextEditingController(text: category?.nameAr),
      TextEditingController(text: category?.nameEn),
    ];
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            context.tr(category == null ? 'addCategory' : 'editCategory'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, label) in const [
                  'Français',
                  'العربية',
                  'English',
                ].indexed) ...[
                  TextField(
                    controller: names[i],
                    maxLength: 120,
                    decoration: InputDecoration(labelText: label),
                    onChanged: (_) => setState(() {}),
                  ),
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
              onPressed: names.every((n) => n.text.trim().isEmpty)
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(context.tr('save')),
            ),
          ],
        ),
      ),
    );
    if (save != true || !context.mounted) return;
    final [fr, ar, en] = [for (final n in names) n.text.trim()];
    final values = CategoriesCompanion(
      // Le nom français sert de repli : il reçoit le premier nom saisi.
      nameFr: Value([fr, ar, en].firstWhere((n) => n.isNotEmpty)),
      nameAr: Value(ar),
      nameEn: Value(en),
    );
    await guard(context, () async {
      if (category == null) {
        await db
            .into(db.categories)
            .insert(
              values.copyWith(
                parentId: Value(parentId),
                custom: const Value(true),
                position: Value(position),
              ),
            );
      } else {
        await (db.update(
          db.categories,
        )..where((c) => c.id.equals(category.id))).write(values);
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final all = ref.watch(categoriesProvider).value ?? const <Category>[];
    final next = all.fold(0, (m, c) => c.position >= m ? c.position + 1 : m);

    Widget actions(Category c) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Switch(
          value: c.enabled,
          onChanged: (v) =>
              (db.update(db.categories)..where((t) => t.id.equals(c.id))).write(
                CategoriesCompanion(enabled: Value(v)),
              ),
        ),
        PopupMenuButton<String>(
          tooltip: context.tr('actions'),
          onSelected: (action) async {
            if (action == 'edit') {
              await _edit(context, db, category: c, position: c.position);
            } else if (action == 'add') {
              await _edit(context, db, parentId: c.id, position: next);
            } else {
              final yes = await confirm(
                context,
                title: context.tr('deleteCategory'),
                body:
                    '${categoryName(context, c)}\n\n${context.tr('deleteCategoryBody')}',
                action: context.tr('delete'),
              );
              if (yes) {
                await (db.delete(
                  db.categories,
                )..where((t) => t.id.equals(c.id))).go();
              }
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(value: 'edit', child: Text(context.tr('edit'))),
            if (c.parentId == null)
              PopupMenuItem(
                value: 'add',
                child: Text(context.tr('addSubcategory')),
              ),
            PopupMenuItem(value: 'delete', child: Text(context.tr('delete'))),
          ],
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('categories'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, db, position: next),
        icon: const Icon(Icons.add),
        label: Text(context.tr('addCategory')),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final g in all.where((c) => c.parentId == null))
            ExpansionTile(
              key: PageStorageKey(g.id),
              title: Text(categoryName(context, g)),
              subtitle: Align(
                alignment: AlignmentDirectional.centerStart,
                child: actions(g),
              ),
              children: [
                for (final c in all.where((c) => c.parentId == g.id))
                  ListTile(
                    title: Text(categoryName(context, c)),
                    trailing: actions(c),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
