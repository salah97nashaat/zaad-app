import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import '../shared/campaigns_hub_screen.dart';
import '../shared/profile_screen.dart';
import 'active_claim_qr_screen.dart';
import 'history_notifications_screen.dart';
import 'home_feed_screen.dart';

class BeneficiaryShell extends StatefulWidget {
  final AppController controller;
  const BeneficiaryShell({super.key, required this.controller});

  @override
  State<BeneficiaryShell> createState() => _BeneficiaryShellState();
}

class _BeneficiaryShellState extends State<BeneficiaryShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final activeTicketsCount = widget.controller.activePendingClaims.length;
    final unreadNotifs = widget.controller.unreadNotificationsCount;

    final pages = [
      HomeFeedScreen(
        controller: widget.controller,
        onClaimSuccess: () => setState(() => _index = 2),
      ),
      CampaignsHubScreen(controller: widget.controller),
      ActiveClaimQrScreen(
        controller: widget.controller,
        onBrowseMeals: () => setState(() => _index = 0),
      ),
      HistoryNotificationsScreen(controller: widget.controller),
      ProfileScreen(controller: widget.controller),
    ];

    final isGuest = widget.controller.isGuest;
    return Column(
      children: [
        if (isGuest)
          Container(
            width: double.infinity,
            color: ZadColors.accent,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  const Icon(Icons.explore_outlined,
                      color: Colors.white, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.t('guest_mode_banner'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ZadColors.primaryDark,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                      minimumSize: const Size(64, 28),
                    ),
                    onPressed: widget.controller.exitGuestMode,
                    child: Text(
                      s.t('register'),
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          DemoRoleSwitcherBar(controller: widget.controller),
        Expanded(
          child: Scaffold(
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar: BottomNavigationBar(
              currentIndex: _index,
              type: BottomNavigationBarType.fixed,
              backgroundColor: ZadColors.surface,
              selectedItemColor: ZadColors.primary,
              unselectedItemColor: ZadColors.textSecondary,
              selectedFontSize: 10.5,
              unselectedFontSize: 10,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w600),
              onTap: (i) {
                setState(() => _index = i);
                if (i == 3 && unreadNotifs > 0) {
                  widget.controller.markAllNotificationsRead();
                }
              },
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.home_outlined),
                  activeIcon: const Icon(Icons.home_rounded),
                  label: s.t('nav_home'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.volunteer_activism_outlined),
                  activeIcon: const Icon(Icons.volunteer_activism_rounded),
                  label: s.t('campaigns_tab'),
                ),
                BottomNavigationBarItem(
                  icon: Badge(
                    isLabelVisible: activeTicketsCount > 0,
                    label: Text('$activeTicketsCount'),
                    child: const Icon(Icons.qr_code_2_outlined),
                  ),
                  activeIcon: Badge(
                    isLabelVisible: activeTicketsCount > 0,
                    label: Text('$activeTicketsCount'),
                    child: const Icon(Icons.qr_code_2_rounded),
                  ),
                  label: s.t('nav_ticket'),
                ),
                BottomNavigationBarItem(
                  icon: Badge(
                    isLabelVisible: unreadNotifs > 0,
                    label: Text('$unreadNotifs'),
                    child: const Icon(Icons.history_rounded),
                  ),
                  activeIcon: Badge(
                    isLabelVisible: unreadNotifs > 0,
                    label: Text('$unreadNotifs'),
                    child: const Icon(Icons.history_rounded),
                  ),
                  label: s.t('nav_history'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.person_outline_rounded),
                  activeIcon: const Icon(Icons.person_rounded),
                  label: s.t('nav_profile'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
