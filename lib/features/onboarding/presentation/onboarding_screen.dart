import 'package:flutter/material.dart';

import '../../settings/application/app_settings_controller.dart';
import '../../settings/domain/app_settings.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({required this.settings, super.key});

  final AppSettingsController settings;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_page == 3) {
      await widget.settings.update(onboardingComplete: true);
      return;
    }
    await _controller.nextPage(
      duration: widget.settings.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    widget.settings.update(onboardingComplete: true),
                child: const Text('Skip'),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (value) => setState(() => _page = value),
                children: [
                  const _WelcomePage(),
                  const _FeaturePage(),
                  _PreferencePage(settings: widget.settings),
                  _AccessibilityPage(settings: widget.settings),
                ],
              ),
            ),
            Semantics(
              label: 'Page ${_page + 1} of 4',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  4,
                  (index) => Container(
                    width: index == _page ? 28 : 10,
                    height: 10,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: index == _page
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                onPressed: _next,
                child: Text(
                  _page == 3 ? 'Start using ClarityBridge' : 'Continue',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.body,
    this.child,
  });

  final Widget icon;
  final String title;
  final String body;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              SizedBox(height: 180, child: Center(child: icon)),
              Text(
                title,
                style: Theme.of(context).textTheme.displaySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                body,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              if (child != null) ...[const SizedBox(height: 24), child!],
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) => const _OnboardingPage(
    icon: Image(image: AssetImage('assets/branding/claritybridge_logo.png')),
    title: 'Welcome to ClarityBridge',
    body:
        'Accessible tools that help you communicate, understand documents, and express choices with pictures.',
  );
}

class _FeaturePage extends StatelessWidget {
  const _FeaturePage();

  @override
  Widget build(BuildContext context) => const _OnboardingPage(
    icon: Icon(Icons.hub_rounded, size: 104),
    title: 'Three kinds of support',
    body:
        'Move easily between speech and sign communication, text and document assistance, and picture-based communication.',
  );
}

class _PreferencePage extends StatelessWidget {
  const _PreferencePage({required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) => _OnboardingPage(
    icon: const Icon(Icons.forum_rounded, size: 104),
    title: 'How do you prefer to communicate?',
    body: 'Choose one now. You can change this at any time.',
    child: DropdownButtonFormField<CommunicationPreference>(
      initialValue: settings.communicationPreference,
      decoration: const InputDecoration(
        labelText: 'Communication preference',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final value in CommunicationPreference.values)
          DropdownMenuItem(value: value, child: Text(value.label)),
      ],
      onChanged: (value) {
        if (value != null) settings.update(communicationPreference: value);
      },
    ),
  );
}

class _AccessibilityPage extends StatelessWidget {
  const _AccessibilityPage({required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) => _OnboardingPage(
    icon: const Icon(Icons.accessibility_new_rounded, size: 104),
    title: 'Make it comfortable',
    body: 'Adjust the experience to work better for you.',
    child: Column(
      children: [
        _TextSizeField(settings: settings),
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
      ],
    ),
  );
}

class _TextSizeField extends StatelessWidget {
  const _TextSizeField({required this.settings});

  final AppSettingsController settings;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<double>(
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
  );
}
