import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../providers/content_provider.dart';
import 'common.dart';

/// Accord explicite avant chaque appel distant, qui peut être payant. Renvoie
/// null si l'utilisateur renonce ou si la limite mensuelle est atteinte.
Future<ContentProvider?> confirmLlm(BuildContext context, WidgetRef ref) async {
  final config = ref.read(llmConfigProvider);
  if (!config.ready) {
    await guard<void>(
      context,
      () async => throw const ProviderException('errLlmMissing'),
    );
    return null;
  }
  final settings = await ref.read(settingsProvider.future);
  final month = await ref.read(monthCostProvider.future);
  if (!context.mounted) return null;
  final limit = settings.number('llm_budget');
  if (limit > 0 && month.cost >= limit) {
    await guard<void>(
      context,
      () async => throw ProviderException(
        'errBudget',
        '${month.cost.toStringAsFixed(3)} / $limit',
      ),
    );
    return null;
  }
  final priced =
      settings.number('llm_price_in') > 0 ||
      settings.number('llm_price_out') > 0;
  final yes = await confirm(
    context,
    title: context.tr('llmConfirmTitle'),
    body:
        '${config.model}\n${Uri.parse(config.baseUrl).host}\n\n'
        '${context.tr('llmConfirmBody')}\n'
        '${priced ? context.tr('llmMonth', month.cost.toStringAsFixed(3)) : context.tr('llmNoPrice')}',
    action: context.tr('llmConfirmAction'),
  );
  return yes ? ref.read(llmProvider) : null;
}
