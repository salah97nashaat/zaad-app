import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import 'create_listing_screen.dart';
import 'donor_dashboard_screen.dart';
import 'donor_history_screen.dart';
import 'qr_scanner_screen.dart';
import 'restaurant_profile_screen.dart';

class DonorShell extends StatefulWidget {
  final AppController controller;
  const DonorShell({super.key, required this.controller});

  @override
  State<DonorShell> createState() => _DonorShellState();
}

class _DonorShellState extends State<DonorShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    final pages = [
      DonorDashboardScreen(
        controller: widget.controller,
        onOpenPublish: () => setState(() => _index = 1),
        onOpenScanner: () => setState(() => _index = 2),
      ),
      CreateListingScreen(
        controller: widget.controller,
        onPublished: () => setState(() => _index = 0),
      ),
      QrScannerScreen(controller: widget.controller),
      DonorHistoryScreen(controller: widget.controller),
      RestaurantProfileScreen(controller: widget.controller),
    ];

    return Column(
      children: [
        DemoRoleSwitcherBar(controller: widget.controller),
        Expanded(
          child: Scaffold(
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.dashboard_outlined),
                  selectedIcon: const Icon(Icons.dashboard_rounded),
                  label: s.t('nav_dashboard'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  selectedIcon: const Icon(Icons.add_circle_rounded),
                  label: s.t('nav_publish'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  selectedIcon: const Icon(Icons.qr_code_scanner_rounded),
                  label: s.t('nav_scan'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.history_rounded),
                  selectedIcon: const Icon(Icons.history_rounded),
                  label: s.t('nav_donor_history'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.storefront_outlined),
                  selectedIcon: const Icon(Icons.storefront_rounded),
                  label: s.t('nav_restaurant'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
