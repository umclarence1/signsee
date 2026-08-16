import 'package:flutter/material.dart';

import '../../../core/widgets/page_layout.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({required this.onSelectSection, super.key});

  final ValueChanged<int> onSelectSection;

  @override
  Widget build(BuildContext context) {
    return PageLayout(
      title: 'How can we help?',
      subtitle:
          'Choose a tool to communicate, work with text, or use pictures.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 720 ? 3 : 1;
          const spacing = 16.0;
          final width =
              (constraints.maxWidth - spacing * (columns - 1)) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              _HomeActionCard(
                width: width,
                icon: Icons.sign_language_rounded,
                title: 'Speech & sign',
                description: 'Tools for spoken and signed communication.',
                buttonLabel: 'Open Communicate',
                onPressed: () => onSelectSection(1),
              ),
              _HomeActionCard(
                width: width,
                icon: Icons.text_snippet_rounded,
                title: 'Text & documents',
                description:
                    'Get help reading, writing, and understanding text.',
                buttonLabel: 'Open Documents',
                onPressed: () => onSelectSection(2),
              ),
              _HomeActionCard(
                width: width,
                icon: Icons.grid_view_rounded,
                title: 'Picture communication',
                description: 'Use clear pictures to express needs and choices.',
                buttonLabel: 'Open Autism',
                onPressed: () => onSelectSection(3),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.onPressed,
  });

  final double width;
  final IconData icon;
  final String title;
  final String description;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Icon(
                      icon,
                      size: 34,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(description, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 24),
              FilledButton(onPressed: onPressed, child: Text(buttonLabel)),
            ],
          ),
        ),
      ),
    );
  }
}
