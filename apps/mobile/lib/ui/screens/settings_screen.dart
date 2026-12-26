import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../domain/scoring.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final s = ref.watch(settingsProvider).value ?? const <String, String>{};
    final month = ref.watch(monthCostProvider).value;
    final key = ref.watch(llmKeyProvider).value;

    Widget field(
      String setting,
      String label, {
      String? helper,
      bool number = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AutoSaveField(
        key: ValueKey(setting),
        label: context.tr(label),
        helper: helper == null ? null : context.tr(helper),
        value: s[setting] ?? '',
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        onSave: (v) => db.putSetting(setting, v.trim()),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settings'))),
      body: ListView(
        padding: pagePadding,
        children: [
          SectionTitle(context.tr('language')),
          Choices(
            values: AppLanguage.values,
            selected: context.language,
            label: (l) => l.label,
            onSelected: (l) => db.putSetting('language', l.code),
          ),
          SectionTitle(context.tr('theme')),
          Choices(
            values: AppTheme.values,
            selected:
                AppTheme.values.asNameMap()[s['theme']] ?? AppTheme.violetAi,
            label: (t) => context.tr('theme_${t.name}'),
            onSelected: (t) => db.putSetting('theme', t.name),
          ),
          SectionTitle(context.tr('phoneVoice')),
          LabeledSlider(
            label: context.tr('voiceRate'),
            value: s.number('tts_rate', 0.5),
            min: 0.2,
            max: 1,
            divisions: 16,
            onChanged: (v) => db.putSetting('tts_rate', '$v'),
          ),
          LabeledSlider(
            label: context.tr('voicePitch'),
            value: s.number('tts_pitch', 1),
            min: 0.5,
            max: 2,
            divisions: 15,
            onChanged: (v) => db.putSetting('tts_pitch', '$v'),
          ),
          SectionTitle(context.tr('llmTitle')),
          Text(context.tr('llmIntro')),
          gap,
          field('llm_url', 'llmUrl', helper: 'llmUrlHelp'),
          field('llm_model', 'llmModel'),
          if (key != null)
            AutoSaveField(
              key: const ValueKey('llm_key'),
              label: context.tr('llmKey'),
              helper: context.tr('llmKeyHelp'),
              value: key,
              obscure: true,
              onSave: (v) => saveLlmKey(ref, v.trim()),
            ),
          gap,
          field('llm_price_in', 'llmPriceIn', number: true),
          field('llm_price_out', 'llmPriceOut', number: true),
          field(
            'llm_budget',
            'llmBudget',
            helper: 'llmBudgetHelp',
            number: true,
          ),
          if (month != null)
            Text(
              '${context.tr('llmMonth', month.cost.toStringAsFixed(3))} '
              '(${context.tr('llmCalls', month.calls)})',
            ),
          SectionTitle(context.tr('scoreWeights')),
          for (final e in defaultWeights.keys)
            LabeledSlider(
              label: context.tr('score_$e'),
              value: s.weights[e]!,
              min: 0,
              max: 40,
              divisions: 40,
              format: (v) => '${v.round()}',
              onChanged: (v) => db.putSetting('weight_$e', '${v.round()}'),
            ),
          SectionTitle(context.tr('about')),
          Text(context.tr('privacy')),
          gap,
          OutlinedButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Viral Factory AI 2027',
              applicationVersion: '1.0.0',
            ),
            child: Text(context.tr('licenses')),
          ),
          TextButton(
            onPressed: () => context.push('/diagnostics'),
            child: Text(context.tr('diagnostics')),
          ),
        ],
      ),
    );
  }
}
