import 'package:flutter/material.dart';

import '../../../core/widgets/module_placeholder.dart';
import '../../../core/widgets/page_layout.dart';

class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PageLayout(
      title: 'Documents',
      subtitle:
          'Accessible help for reading, writing, and understanding content.',
      child: Column(
        children: [
          ModulePlaceholder(
            icon: Icons.document_scanner_rounded,
            title: 'Document assistance',
            description:
                'Import or scan a document and make its content easier to use.',
          ),
          SizedBox(height: 16),
          ModulePlaceholder(
            icon: Icons.edit_note_rounded,
            title: 'Writing assistance',
            description:
                'Draft, simplify, summarize, and improve written text.',
          ),
        ],
      ),
    );
  }
}
