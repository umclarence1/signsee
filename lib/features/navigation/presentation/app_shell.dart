import 'package:flutter/material.dart';

import '../../autism/presentation/autism_screen.dart';
import '../../communication/presentation/communication_screen.dart';
import '../../documents/presentation/documents_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../domain/app_destination.dart';

class AppShell extends StatefulWidget {
  const AppShell({required this.onOpenSettings, super.key});

  final ValueChanged<BuildContext> onOpenSettings;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  var _selectedIndex = 0;

  void _select(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 800;
        final screens = <Widget>[
          HomeScreen(onSelectSection: _select),
          const CommunicationScreen(),
          const DocumentsScreen(),
          const AutismScreen(),
        ];
        final body = SafeArea(
          child: IndexedStack(index: _selectedIndex, children: screens),
        );

        return Scaffold(
          appBar: AppBar(
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: AssetImage(
                    'assets/branding/claritybridge_logo.png',
                  ),
                ),
                SizedBox(width: 12),
                Text('ClarityBridge'),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Settings',
                onPressed: () => widget.onOpenSettings(context),
                icon: const Icon(Icons.settings_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: useRail
              ? Row(
                  children: [
                    SafeArea(
                      child: NavigationRail(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: _select,
                        labelType: NavigationRailLabelType.all,
                        leading: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Semantics(
                            label: 'ClarityBridge',
                            child: const CircleAvatar(
                              radius: 24,
                              backgroundImage: AssetImage(
                                'assets/branding/claritybridge_logo.png',
                              ),
                            ),
                          ),
                        ),
                        destinations: [
                          for (final destination in AppDestination.values)
                            NavigationRailDestination(
                              icon: Icon(destination.icon),
                              selectedIcon: Icon(destination.selectedIcon),
                              label: Text(destination.label),
                            ),
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                )
              : body,
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final destination in AppDestination.values)
                      NavigationDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: destination.label,
                      ),
                  ],
                ),
        );
      },
    );
  }
}
