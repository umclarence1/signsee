import 'package:flutter/material.dart';

import 'app/app.dart';
import 'features/settings/application/app_settings_controller.dart';
import 'features/settings/data/app_settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettingsController(SharedPreferencesSettingsRepository());
  await settings.load();
  runApp(ClarityBridgeApp(settings: settings));
}
