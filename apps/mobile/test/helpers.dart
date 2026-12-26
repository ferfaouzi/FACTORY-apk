import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:viral_factory/data/database.dart';

AppDatabase memoryDatabase() => AppDatabase(NativeDatabase.memory());

/// Les tests utilisent sinon une police factice sans lettres arabes.
Future<void> loadCairo() async {
  final loader = FontLoader('Cairo')
    ..addFont(
      File('assets/fonts/Cairo.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  await loader.load();
}
