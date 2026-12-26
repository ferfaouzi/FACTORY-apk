# Viral Factory AI 2027

Application Android pour passer d'une idée à une vidéo courte prête à partager,
sans compte et sans Internet pour toute la création locale.

- État réel de chaque fonction : [STATUS.md](STATUS.md)
- Plan et backlog : [PLAN.md](PLAN.md)
- Architecture : [ARCHITECTURE.md](ARCHITECTURE.md)
- Installer l'APK : [docs/INSTALLATION_ANDROID.md](docs/INSTALLATION_ANDROID.md)
- Utilisation, en français et en arabe : [docs/GUIDE_UTILISATION.md](docs/GUIDE_UTILISATION.md)
- Configurer l'IA de texte : [docs/API_IA.md](docs/API_IA.md)
- TikTok : [docs/TIKTOK.md](docs/TIKTOK.md)

## Compiler

Il faut Flutter 3.50.4, Java 17 ou plus récent, le SDK Android 36 et, pour les tests, FFmpeg.

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

L'APK se trouve dans `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
Pour téléphones récents seulement, plus léger : ajoute `--target-platform android-arm64`.

Après une modification de `lib/data/database.dart` : `dart run build_runner build`.

Pour produire la vidéo d'exemple sur ton ordinateur :

```bash
EXAMPLE_OUT=build/exemple flutter test test/example_render_test.dart
```

## Licence

GPL 3.0, car l'application embarque l'encodeur x264. La police Cairo est sous licence OFL.
