import 'package:flutter/material.dart';

import '../../../core/widgets/module_placeholder.dart';
import '../../../core/widgets/page_layout.dart';

class AutismScreen extends StatelessWidget {
  const AutismScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PageLayout(
      title: 'Autism',
      subtitle:
          'Picture-based tools for expressing needs, feelings, and choices.',
      child: Column(
        children: [
          ModulePlaceholder(
            icon: Icons.dashboard_customize_rounded,
            title: 'Picture board',
            description:
                'Choose familiar pictures to build and share a message.',
          ),
          SizedBox(height: 16),
          ModulePlaceholder(
            icon: Icons.route_rounded,
            title: 'Visual routines',
            description: 'Create predictable, step-by-step picture routines.',
          ),
        ],
      ),
    );
  }
}
