import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/app_state.dart';
import 'data/database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sélecteur de photos d'Android : seules les images et vidéos sont proposées.
  final picker = ImagePickerPlatform.instance;
  if (picker is ImagePickerAndroid) picker.useAndroidPhotoPicker = true;
  final Directory root = await getApplicationSupportDirectory();
  runApp(
    ProviderScope(
      overrides: [
        rootDirProvider.overrideWithValue(root),
        databaseProvider.overrideWith((ref) {
          final db = AppDatabase();
          ref.onDispose(db.close);
          return db;
        }),
      ],
      child: const ViralFactoryApp(),
    ),
  );
}
