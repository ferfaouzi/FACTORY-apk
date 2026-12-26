import 'idea_templates.dart';
import 'scene_models.dart';

/// Demande de génération d'idées.
class IdeaRequest {
  const IdeaRequest({
    required this.topic,
    required this.categoryName,
    required this.language,
    required this.country,
    required this.audience,
    required this.durationSec,
    required this.count,
    this.strategies = const {},
    this.existingTitles = const [],
  });

  final String topic;
  final String categoryName;

  /// tn, ar, fr ou en.
  final String language;
  final String country;
  final String audience;
  final int durationSec;
  final int count;

  /// Vide = toutes les stratégies.
  final Set<Strategy> strategies;
  final List<String> existingTitles;

  String get subject => topic.trim().isEmpty ? categoryName : topic.trim();
}

class IdeaDraft {
  const IdeaDraft({
    required this.title,
    required this.hook,
    required this.summary,
    required this.strategy,
  });
  final String title;
  final String hook;
  final String summary;
  final Strategy strategy;
}

class SceneDraft {
  const SceneDraft({
    required this.durationMs,
    required this.narration,
    required this.caption,
    this.direction = const SceneDirection(),
    this.edit = const SceneEdit(),
  });
  final int durationMs;
  final String narration;
  final String caption;
  final SceneDirection direction;
  final SceneEdit edit;
}

class ScriptRequest {
  const ScriptRequest({
    required this.title,
    required this.hook,
    required this.summary,
    required this.topic,
    required this.strategy,
    required this.language,
    required this.durationSec,
  });
  final String title;
  final String hook;
  final String summary;
  final String topic;
  final Strategy strategy;
  final String language;
  final int durationSec;
}

class ScriptDraft {
  const ScriptDraft({
    required this.altTitles,
    required this.description,
    required this.hashtags,
    required this.scenes,
  });
  final List<String> altTitles;
  final String description;
  final String hashtags;
  final List<SceneDraft> scenes;
}
