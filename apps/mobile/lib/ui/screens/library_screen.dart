import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../render/illustrations.dart';
import '../widgets/common.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _kind = 'image';

  @override
  Widget build(BuildContext context) {
    final media = (ref.watch(mediaProvider).value ?? const <MediaAsset>[])
        .where((m) => m.kind == _kind)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('navLibrary'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => importVisuals(context, ref),
                  icon: const Icon(Icons.add_photo_alternate),
                  label: Text(context.tr('importVisual')),
                ),
                OutlinedButton.icon(
                  onPressed: () => importAudio(context, ref),
                  icon: const Icon(Icons.audio_file),
                  label: Text(context.tr('importAudio')),
                ),
                OutlinedButton.icon(
                  onPressed: () => pickIllustration(context, ref),
                  icon: const Icon(Icons.brush),
                  label: Text(context.tr('illustrations')),
                ),
              ],
            ),
          ),
          Choices(
            values: const ['image', 'video', 'audio'],
            selected: _kind,
            label: (k) => context.tr('kind_$k'),
            onSelected: (k) => setState(() => _kind = k),
          ),
          Expanded(
            child: media.isEmpty
                ? EmptyState(Icons.perm_media, context.tr('noMedia'))
                : ListView.builder(
                    padding: pagePadding,
                    itemCount: media.length,
                    itemBuilder: (context, i) => MediaTile(
                      media[i],
                      trailing: IconButton(
                        tooltip: context.tr('delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final yes = await confirm(
                            context,
                            title: context.tr('deleteMedia'),
                            body: context.tr('deleteMediaBody'),
                            action: context.tr('delete'),
                          );
                          if (yes) {
                            await ref
                                .read(mediaServiceProvider)
                                .remove(media[i]);
                          }
                        },
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class MediaThumb extends StatelessWidget {
  const MediaThumb(this.asset, {super.key, this.size = 56});
  final MediaAsset? asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final a = asset;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: a?.kind == 'image'
            ? Image.file(
                File(a!.path),
                fit: BoxFit.cover,
                cacheWidth: 240,
                errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
              )
            : ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Icon(switch (a?.kind) {
                  'video' => Icons.videocam,
                  'audio' => Icons.graphic_eq,
                  _ => Icons.image_outlined,
                }),
              ),
      ),
    );
  }
}

class MediaTile extends StatelessWidget {
  const MediaTile(this.asset, {super.key, this.trailing, this.onTap});
  final MediaAsset asset;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: MediaThumb(asset),
    title: ContentText(asset.name, maxLines: 1),
    subtitle: Text(
      '${context.tr('source_${asset.source}')} · '
      '${(asset.bytes / 1024 / 1024).toStringAsFixed(1)} Mo',
    ),
    trailing: trailing,
    onTap: onTap,
  );
}

/// Photos et vidéos par le sélecteur du système, sans autorisation globale.
Future<List<MediaAsset>> importVisuals(
  BuildContext context,
  WidgetRef ref,
) async =>
    await guard(context, () async {
      final files = await ImagePicker().pickMultipleMedia();
      return [
        for (final f in files)
          await ref.read(mediaServiceProvider).import(f.path, name: f.name),
      ];
    }) ??
    const [];

Future<MediaAsset?> importAudio(BuildContext context, WidgetRef ref) =>
    guard<MediaAsset?>(context, () async {
      final file = await FilePicker.pickFile(type: FileType.audio);
      if (file == null) return null;
      var path = file.path;
      File? copy;
      if (path == null) {
        // Fichier fourni par une autre application : lire son contenu.
        copy = await ref.read(mediaServiceProvider).newFile('tmp');
        await copy.openWrite().addStream(file.readAsByteStream());
        path = copy.path;
      }
      try {
        return await ref
            .read(mediaServiceProvider)
            .import(path, name: file.name);
      } finally {
        await copy?.delete();
      }
    });

Future<MediaAsset?> pickIllustration(
  BuildContext context,
  WidgetRef ref,
) async {
  final kind = await showModalBottomSheet<Illustration>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.8,
      child: GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: 3,
        childAspectRatio: 9 / 18,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (final k in Illustration.values)
            InkWell(
              onTap: () => Navigator.pop(context, k),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: FittedBox(
                        child: CustomPaint(
                          size: illustrationSize,
                          painter: _IllustrationPainter(k),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    context.tr('art_${k.name}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
  if (kind == null || !context.mounted) return null;
  final name = context.tr('art_${kind.name}');
  return guard(
    context,
    () => ref.read(mediaServiceProvider).addIllustration(kind, name),
  );
}

class _IllustrationPainter extends CustomPainter {
  const _IllustrationPainter(this.kind);
  final Illustration kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    paintIllustration(canvas, kind);
  }

  @override
  bool shouldRepaint(_IllustrationPainter old) => old.kind != kind;
}

/// Choix d'un média déjà présent, avec import possible depuis la feuille.
Future<MediaAsset?> pickMedia(
  BuildContext context,
  WidgetRef ref, {
  required Set<String> kinds,
}) => showModalBottomSheet<MediaAsset>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheet) => FractionallySizedBox(
    heightFactor: 0.8,
    child: Consumer(
      builder: (sheet, ref, _) {
        final media = (ref.watch(mediaProvider).value ?? const <MediaAsset>[])
            .where((m) => kinds.contains(m.kind))
            .toList();
        void done(MediaAsset? a) {
          if (a != null && sheet.mounted) Navigator.pop(sheet, a);
        }

        return ListView(
          padding: pagePadding,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (kinds.contains('image')) ...[
                  FilledButton.icon(
                    onPressed: () async =>
                        done((await importVisuals(sheet, ref)).firstOrNull),
                    icon: const Icon(Icons.add_photo_alternate),
                    label: Text(sheet.tr('importVisual')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async =>
                        done(await pickIllustration(sheet, ref)),
                    icon: const Icon(Icons.brush),
                    label: Text(sheet.tr('illustrations')),
                  ),
                ] else
                  FilledButton.icon(
                    onPressed: () async => done(await importAudio(sheet, ref)),
                    icon: const Icon(Icons.audio_file),
                    label: Text(sheet.tr('importAudio')),
                  ),
              ],
            ),
            gap,
            if (media.isEmpty) Text(sheet.tr('noMedia')),
            for (final m in media) MediaTile(m, onTap: () => done(m)),
          ],
        );
      },
    ),
  ),
);
