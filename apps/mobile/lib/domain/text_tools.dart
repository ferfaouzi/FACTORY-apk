/// Outils de texte communs au score, à la détection de doublons et aux sous-titres.
library;

final _arabicMarks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u0640]');
final _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _arabicLetter = RegExp('[\u0600-\u06FF\u0750-\u077F]');

bool isRtl(String text) {
  final letter = RegExp(r'\p{L}', unicode: true).firstMatch(text)?.group(0);
  return letter != null && _arabicLetter.hasMatch(letter);
}

/// Minuscules, sans voyelles arabes ni variantes d'alif.
String normalize(String text) => text
    .toLowerCase()
    .replaceAll(_arabicMarks, '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll(_nonWord, ' ')
    .trim();

Set<String> tokens(String text) =>
    normalize(text).split(' ').where((w) => w.length > 1).toSet();

/// Indice de Jaccard entre 0 (rien en commun) et 1 (mêmes mots).
double similarity(String a, String b) {
  final x = tokens(a), y = tokens(b);
  if (x.isEmpty || y.isEmpty) return 0;
  return x.intersection(y).length / x.union(y).length;
}

int wordCount(String text) =>
    text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
