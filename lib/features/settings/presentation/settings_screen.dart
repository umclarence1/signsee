import 'package:flutter/material.dart';

import '../application/app_settings_controller.dart';
import '../domain/app_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.settings, super.key});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Accessibility',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<double>(
            initialValue: settings.textScale,
            decoration: const InputDecoration(
              labelText: 'Text size',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 1, child: Text('Standard')),
              DropdownMenuItem(value: 1.15, child: Text('Large')),
              DropdownMenuItem(value: 1.3, child: Text('Extra large')),
            ],
            onChanged: (value) {
              if (value != null) settings.update(textScale: value);
            },
          ),
          SwitchListTile(
            title: const Text('High contrast'),
            value: settings.highContrast,
            onChanged: (value) => settings.update(highContrast: value),
          ),
          SwitchListTile(
            title: const Text('Reduce motion'),
            value: settings.reduceMotion,
            onChanged: (value) => settings.update(reduceMotion: value),
          ),
          const SizedBox(height: 24),
          Text(
            'Communication',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<CommunicationPreference>(
            initialValue: settings.communicationPreference,
            decoration: const InputDecoration(
              labelText: 'Preferred method',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final value in CommunicationPreference.values)
                DropdownMenuItem(value: value, child: Text(value.label)),
            ],
            onChanged: (value) {
              if (value != null) {
                settings.update(communicationPreference: value);
              }
            },
          ),
          const SizedBox(height: 32),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundImage: AssetImage(
                'assets/branding/claritybridge_logo.png',
              ),
            ),
            title: Text('ClarityBridge'),
            subtitle: Text('Version 1.0.0'),
          ),
        ],
      ),
    );
  }
}
