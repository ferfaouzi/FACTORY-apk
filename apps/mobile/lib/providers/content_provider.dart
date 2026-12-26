import '../domain/drafts.dart';

/// Source d'idées et de scénarios. Une implémentation par fournisseur.
abstract interface class ContentProvider {
  /// Origine enregistrée avec chaque idée : 'template' ou 'llm'.
  String get origin;

  Future<List<IdeaDraft>> ideas(IdeaRequest request);
  Future<ScriptDraft> script(ScriptRequest request);

  /// Nouvelle version d'une seule scène, à la position [index].
  Future<SceneDraft> scene(
    ScriptRequest request,
    List<SceneDraft> all,
    int index,
  );
}

/// Erreur lisible : [key] est une clé de traduction, [detail] le détail technique.
class ProviderException implements Exception {
  const ProviderException(this.key, [this.detail = '']);
  final String key;
  final String detail;
  @override
  String toString() => detail.isEmpty ? key : '$key : $detail';
}
