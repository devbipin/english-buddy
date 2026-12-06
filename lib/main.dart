import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/models/settings.dart';
import 'core/providers.dart';
import 'core/repositories/content_repository.dart';
import 'core/services/local_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  final db = await LocalDatabase.open();
  final content = await ContentRepository().load();
  final settings = AppSettings.decode(await db.getKv('settings'));
  runApp(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      contentProvider.overrideWithValue(content),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: const EnglishBuddyApp(),
  ));
}
