import 'package:flutter/material.dart';

import '../data/app_settings_repository.dart';
import '../domain/app_settings.dart';

class AppSettingsController extends ChangeNotifier {
  AppSettingsController(this._repository);

  final AppSettingsRepository _repository;
  var _settings = const AppSettings();

  bool get onboardingComplete => _settings.onboardingComplete;
  double get textScale => _settings.textScale;
  bool get highContrast => _settings.highContrast;
  bool get reduceMotion => _settings.reduceMotion;
  ThemeMode get themeMode => _settings.themeMode;
  CommunicationPreference get communicationPreference =>
      _settings.communicationPreference;

  Future<void> load() async {
    _settings = await _repository.read();
    notifyListeners();
  }

  Future<void> update({
    bool? onboardingComplete,
    double? textScale,
    bool? highContrast,
    bool? reduceMotion,
    ThemeMode? themeMode,
    CommunicationPreference? communicationPreference,
  }) async {
    _settings = AppSettings(
      onboardingComplete: onboardingComplete ?? _settings.onboardingComplete,
      textScale: textScale ?? _settings.textScale,
      highContrast: highContrast ?? _settings.highContrast,
      reduceMotion: reduceMotion ?? _settings.reduceMotion,
      themeMode: themeMode ?? _settings.themeMode,
      communicationPreference:
          communicationPreference ?? _settings.communicationPreference,
    );
    notifyListeners();
    await _repository.write(_settings);
  }
}
