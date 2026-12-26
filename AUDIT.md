# Audit initial (26 décembre 2026)

- **Dépôt existant** : aucun. Le projet a été créé de zéro.
- **Environnement** : Linux, Java 21, Flutter 3.50.4 (stable), Dart 3.14.4, SDK Android 36, NDK 28.2.

## Vérifications faites avant de coder

| Point | Constat | Décision |
|---|---|---|
| `ffmpeg_kit_flutter` | Le projet d'origine n'est plus développé | Reprise maintenue `ffmpeg_kit_flutter_new_min_gpl` 4.0.2 |
| Licence de x264 | GPL | L'application est distribuée sous GPL 3.0 |
| Material | Flutter 3.50 utilise le paquet séparé `material_ui` | Paquet adopté dans tout le code |
| TikTok, application réservée à un usage personnel | Refusée par les règles de publication directe | Partage manuel en phase 1, voir docs/TIKTOK.md |

## Risques connus

- `flutter_tts` utilise encore une ancienne intégration Kotlin : Flutter annonce qu'une version future la refusera.
- Une voix tunisienne est rarement disponible sur Android.
- Changer la licence GPL demanderait de remplacer x264, par exemple par l'encodeur matériel du téléphone.
