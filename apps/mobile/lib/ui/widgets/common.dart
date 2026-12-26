import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../data/media_service.dart';
import '../../domain/text_tools.dart';
import '../../providers/content_provider.dart';
import '../../render/video_renderer.dart';

const gap = SizedBox(height: 12);
const pagePadding = EdgeInsets.fromLTRB(16, 12, 16, 32);

/// Message lisible, avec le détail technique quand il existe.
String describeError(BuildContext context, Object error) {
  final (key, detail) = switch (error) {
    ProviderException e => (e.key, e.detail),
    MediaException e => (e.key, e.detail),
    RenderException e => (e.key, e.detail),
    _ => ('errUnknown', '$error'),
  };
  final text = context.tr(key);
  return detail.isEmpty ? text : '$text\n$detail';
}

/// Exécute une action et montre l'erreur éventuelle au lieu de la perdre.
Future<T?> guard<T>(BuildContext context, Future<T> Function() action) async {
  try {
    return await action();
  } catch (error) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.error_outline),
          title: Text(context.tr('error')),
          content: SingleChildScrollView(
            child: SelectableText(describeError(context, error)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('close')),
            ),
          ],
        ),
      );
    }
    return null;
  }
}

void toast(BuildContext context, String key, [Object? x]) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.tr(key, x))));

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.text, {super.key, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
          gap,
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[gap, action!],
        ],
      ),
    ),
  );
}

/// Texte affiché dans son propre sens de lecture, quelle que soit la langue
/// de l'interface.
class ContentText extends StatelessWidget {
  const ContentText(this.text, {super.key, this.style, this.maxLines});
  final String text;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: style,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    textDirection: isRtl(text) ? TextDirection.rtl : TextDirection.ltr,
  );
}

/// Champ enregistré automatiquement après une courte pause de frappe.
class AutoSaveField extends StatefulWidget {
  const AutoSaveField({
    super.key,
    required this.label,
    required this.value,
    required this.onSave,
    this.maxLines = 1,
    this.obscure = false,
    this.keyboardType,
    this.helper,
  });

  final String label;
  final String value;
  final Future<void> Function(String) onSave;
  final int maxLines;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? helper;

  @override
  State<AutoSaveField> createState() => _AutoSaveFieldState();
}

class _AutoSaveFieldState extends State<AutoSaveField> {
  late final _controller = TextEditingController(text: widget.value);
  late String _saved = widget.value;
  Timer? _timer;

  @override
  void didUpdateWidget(AutoSaveField old) {
    super.didUpdateWidget(old);
    // Valeur changée ailleurs (régénération…) et aucune saisie en attente.
    if (widget.value != old.value &&
        widget.value != _saved &&
        _controller.text == _saved) {
      _controller.text = _saved = widget.value;
    }
  }

  void _flush() {
    _timer?.cancel();
    final text = _controller.text;
    if (text == _saved) return;
    _saved = text;
    unawaited(widget.onSave(text));
  }

  @override
  void dispose() {
    _flush();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => TextField(
      controller: _controller,
      maxLines: widget.obscure ? 1 : widget.maxLines,
      minLines: 1,
      obscureText: widget.obscure,
      keyboardType: widget.keyboardType,
      textDirection: _controller.text.isEmpty
          ? null
          : isRtl(_controller.text)
          ? TextDirection.rtl
          : TextDirection.ltr,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helper,
        helperMaxLines: 4,
      ),
      onChanged: (_) {
        _timer?.cancel();
        _timer = Timer(const Duration(milliseconds: 500), _flush);
      },
    ),
  );
}

class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions = 20,
    this.format,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final String Function(double)? format;

  @override
  Widget build(BuildContext context) {
    final shown = format?.call(value) ?? value.toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label : $shown'),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          label: shown,
          semanticFormatterCallback: format,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });
  final Iterable<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final v in values)
        ChoiceChip(
          label: Text(label(v)),
          selected: v == selected,
          onSelected: (_) => onSelected(v),
        ),
    ],
  );
}
