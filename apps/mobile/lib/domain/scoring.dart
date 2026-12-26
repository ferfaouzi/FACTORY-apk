import 'idea_templates.dart';
import 'text_tools.dart';

/// Critères et poids initiaux, modifiables dans les paramètres.
const defaultWeights = <String, double>{
  'hook': 20,
  'relevance': 20,
  'originality': 15,
  'clarity': 10,
  'share': 15,
  'emotion': 10,
  'feasibility': 10,
};

class ScoreItem {
  const ScoreItem(this.value, this.reason);

  /// De 0 à 1.
  final double value;

  /// Clé de traduction, avec éventuellement « |valeur ».
  final String reason;

  Map<String, dynamic> toJson() => {'value': value, 'reason': reason};
  factory ScoreItem.fromJson(Map<String, dynamic> m) =>
      ScoreItem((m['value'] as num).toDouble(), m['reason'] as String);
}

class IdeaScore {
  const IdeaScore(this.total, this.items);
  final double total;
  final Map<String, ScoreItem> items;
}

/// Estimation heuristique calculée sur le texte de l'idée. Elle sert à classer
/// des idées entre elles et ne prédit aucun nombre de vues.
IdeaScore scoreIdea({
  required String title,
  required String hook,
  required String summary,
  required String topic,
  required String categoryName,
  required Strategy strategy,
  required int durationSec,
  required Iterable<String> existing,
  Map<String, double> weights = defaultWeights,
}) {
  final items = <String, ScoreItem>{};

  final words = wordCount(hook);
  final punch = RegExp(r'[?؟!…]|\d').hasMatch(hook) ? 0.15 : 0.0;
  items['hook'] = switch (words) {
    0 => const ScoreItem(0, 'reasonHookMissing'),
    <= 8 => ScoreItem(0.8 + punch, 'reasonHookShort|$words'),
    <= 14 => ScoreItem(0.55 + punch, 'reasonHookMedium|$words'),
    _ => ScoreItem(0.25 + punch, 'reasonHookLong|$words'),
  };

  final wanted = tokens('$topic $categoryName');
  final shared = tokens('$title $summary').intersection(wanted).length;
  items['relevance'] = shared == 0
      ? const ScoreItem(0.35, 'reasonOffTopic')
      : ScoreItem(
          (0.7 + 0.1 * shared).clamp(0.0, 1.0).toDouble(),
          'reasonOnTopic|$shared',
        );

  var closest = 0.0;
  for (final other in existing) {
    final s = similarity(title, other);
    if (s > closest) closest = s;
  }
  items['originality'] = ScoreItem(
    1 - closest,
    'reasonSimilarity|${(closest * 100).round()}',
  );

  final summaryWords = wordCount(summary);
  items['clarity'] = summaryWords == 0
      ? const ScoreItem(0.3, 'reasonNoSummary')
      : summaryWords <= 25
      ? ScoreItem(0.9, 'reasonClear|$summaryWords')
      : ScoreItem(0.6, 'reasonWordy|$summaryWords');

  final (share, emotion) = strategy.prior;
  items['share'] = ScoreItem(share, 'reasonPrior');
  items['emotion'] = ScoreItem(emotion, 'reasonPrior');

  items['feasibility'] = switch (durationSec) {
    <= 30 => ScoreItem(0.95, 'reasonDuration|$durationSec'),
    <= 60 => ScoreItem(0.75, 'reasonDuration|$durationSec'),
    _ => ScoreItem(0.5, 'reasonDuration|$durationSec'),
  };

  var sum = 0.0, totalWeight = 0.0;
  items.forEach((key, item) {
    final w = weights[key] ?? 0;
    sum += w * item.value;
    totalWeight += w;
  });
  return IdeaScore(totalWeight == 0 ? 0 : 100 * sum / totalWeight, items);
}

/// Points de conformité à vérifier par l'auteur, sous forme de clés.
List<String> complianceRisks(String text) {
  final t = normalize(text);
  bool has(String pattern) => RegExp(pattern).hasMatch(t);
  return [
    if (has(r'sante|medic|maladie|health|disease|صح|دواء|مرض')) 'riskHealth',
    if (has(r'actualit|news|اخبار')) 'riskNews',
    if (has(r'argent|financ|money|invest|مال|فلوس')) 'riskMoney',
    if (has(r'enfant|children|kids|اطفال|صغار')) 'riskChildren',
    if (has(r'publicit|promo|advert|اشهار')) 'riskAds',
    if (has(r'electric|كهرب|securit|safety|سلام')) 'riskSafety',
  ];
}
