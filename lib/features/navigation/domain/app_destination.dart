import 'package:flutter/material.dart';

enum AppDestination {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  communicate(
    'Communicate',
    Icons.record_voice_over_outlined,
    Icons.record_voice_over_rounded,
  ),
  documents('Documents', Icons.description_outlined, Icons.description_rounded),
  autism('Autism', Icons.grid_view_outlined, Icons.grid_view_rounded);

  const AppDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
