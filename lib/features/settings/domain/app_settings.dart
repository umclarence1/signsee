import 'package:flutter/material.dart';

enum CommunicationPreference { speech, sign, text, pictures, noPreference }

extension CommunicationPreferenceLabel on CommunicationPreference {
  String get label => switch (this) {
    CommunicationPreference.speech => 'Speech',
    CommunicationPreference.sign => 'Sign',
    CommunicationPreference.text => 'Text',
    CommunicationPreference.pictures => 'Pictures',
    CommunicationPreference.noPreference => 'No preference',
  };
}

class AppSettings {
  const AppSettings({
    this.onboardingComplete = false,
    this.textScale = 1,
    this.highContrast = false,
    this.reduceMotion = false,
    this.themeMode = ThemeMode.system,
    this.communicationPreference = CommunicationPreference.noPreference,
  });

  final bool onboardingComplete;
  final double textScale;
  final bool highContrast;
  final bool reduceMotion;
  final ThemeMode themeMode;
  final CommunicationPreference communicationPreference;
}
