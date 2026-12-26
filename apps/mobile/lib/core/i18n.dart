import 'package:material_ui/material_ui.dart';

import 'strings.dart';

enum AppLanguage {
  tn('tn', 'تونسي', Locale('ar', 'TN')),
  ar('ar', 'العربية', Locale('ar')),
  fr('fr', 'Français', Locale('fr')),
  en('en', 'English', Locale('en'));

  const AppLanguage(this.code, this.label, this.locale);
  final String code;
  final String label;
  final Locale locale;

  static AppLanguage byCode(String? code) =>
      values.where((l) => l.code == code).firstOrNull ?? fr;

  /// Avant tout choix, suivre la langue du téléphone.
  static AppLanguage forDevice(Locale device) =>
      values.where((l) => l.locale == device).firstOrNull ??
      byCode(device.languageCode);
}

/// Traduction de [key] ; [x] remplace « {x} ». Une clé inconnue est renvoyée
/// telle quelle, pour rester visible au lieu de disparaître.
String translate(AppLanguage language, String key, [Object? x]) {
  final row = strings[key];
  if (row == null) return key;
  final text = switch (language) {
    AppLanguage.fr => row.$1,
    AppLanguage.en => row.$2,
    AppLanguage.ar => row.$3,
    AppLanguage.tn => row.$4 ?? row.$3,
  };
  return x == null ? text : text.replaceAll('{x}', '$x');
}

extension Translate on BuildContext {
  AppLanguage get language {
    final locale = Localizations.localeOf(this);
    return AppLanguage.values.firstWhere(
      (l) => l.locale == locale,
      orElse: () => AppLanguage.fr,
    );
  }

  String tr(String key, [Object? x]) => translate(language, key, x);

  /// Raison d'un score, enregistrée sous la forme « clé|valeur ».
  String trReason(String reason) {
    final parts = reason.split('|');
    return tr(parts.first, parts.length > 1 ? parts[1] : null);
  }
}
