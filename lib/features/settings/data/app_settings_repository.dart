import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

abstract interface class AppSettingsRepository {
  Future<AppSettings> read();
  Future<void> write(AppSettings settings);
}

class SharedPreferencesSettingsRepository implements AppSettingsRepository {
  static const _onboardingKey = 'onboarding_complete';
  static const _textScaleKey = 'text_scale';
  static const _highContrastKey = 'high_contrast';
  static const _reduceMotionKey = 'reduce_motion';
  static const _themeModeKey = 'theme_mode';
  static const _communicationKey = 'communication_preference';

  @override
  Future<AppSettings> read() async {
    final preferences = await SharedPreferences.getInstance();
    return AppSettings(
      onboardingComplete: preferences.getBool(_onboardingKey) ?? false,
      textScale: preferences.getDouble(_textScaleKey) ?? 1,
      highContrast: preferences.getBool(_highContrastKey) ?? false,
      reduceMotion: preferences.getBool(_reduceMotionKey) ?? false,
      themeMode: ThemeMode.values.byName(
        preferences.getString(_themeModeKey) ?? ThemeMode.system.name,
      ),
      communicationPreference: CommunicationPreference.values.byName(
        preferences.getString(_communicationKey) ??
            CommunicationPreference.noPreference.name,
      ),
    );
  }

  @override
  Future<void> write(AppSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setBool(_onboardingKey, settings.onboardingComplete),
      preferences.setDouble(_textScaleKey, settings.textScale),
      preferences.setBool(_highContrastKey, settings.highContrast),
      preferences.setBool(_reduceMotionKey, settings.reduceMotion),
      preferences.setString(_themeModeKey, settings.themeMode.name),
      preferences.setString(
        _communicationKey,
        settings.communicationPreference.name,
      ),
    ]);
  }
}

class MemorySettingsRepository implements AppSettingsRepository {
  MemorySettingsRepository([this.value = const AppSettings()]);

  AppSettings value;

  @override
  Future<AppSettings> read() async => value;

  @override
  Future<void> write(AppSettings settings) async => value = settings;
}
