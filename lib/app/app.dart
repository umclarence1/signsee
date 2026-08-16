import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/navigation/presentation/app_shell.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/settings/application/app_settings_controller.dart';
import '../features/settings/presentation/settings_screen.dart';

class ClarityBridgeApp extends StatelessWidget {
  const ClarityBridgeApp({required this.settings, super.key});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        title: 'ClarityBridge',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(highContrast: settings.highContrast),
        darkTheme: AppTheme.dark(highContrast: settings.highContrast),
        themeMode: settings.themeMode,
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(settings.textScale),
              disableAnimations:
                  settings.reduceMotion || mediaQuery.disableAnimations,
            ),
            child: child!,
          );
        },
        home: settings.onboardingComplete
            ? AppShell(
                onOpenSettings: (context) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(settings: settings),
                  ),
                ),
              )
            : OnboardingScreen(settings: settings),
      ),
    );
  }
}
