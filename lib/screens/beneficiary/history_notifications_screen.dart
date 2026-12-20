import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';

class HistoryNotificationsScreen extends StatelessWidget {
  final AppController controller;
  const HistoryNotificationsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final user = controller.currentUser;
    final total = user?.weeklyQuota ?? 3;
    final remaining = controller.weeklyRemainingQuota;
    final used = controller.weeklyUsedQuota;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
    final fmt = DateFormat('dd/MM HH:mm');

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('nav_history')),
          bottom: TabBar(
            tabs: [
              Tab(text: s.t('my_history')),
              Tab(text: s.t('notifications')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: ZadColors.primaryLight,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.t('weekly_quota'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                            Text(
                              '$remaining / $total ${s.t('quota_remaining')}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ZadColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 10,
                            backgroundColor: Colors.white,
                            color: ZadColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (controller.myClaims.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        s.t('no_active_claim'),
                        style: const TextStyle(color: ZadColors.textSecondary),
                      ),
                    ),
                  )
                else
                  ...controller.myClaims.map((c) {
                    final (label, color) = switch (c.status) {
                      ClaimStatus.pending => (
                          s.t('status_pending'),
                          ZadColors.accent
                        ),
                      ClaimStatus.pickedUp => (
                          s.t('status_picked_up'),
                          ZadColors.success
                        ),
                      ClaimStatus.cancelled => (
                          s.t('status_cancelled'),
                          ZadColors.textSecondary
                        ),
                      ClaimStatus.noShow => (
                          s.t('status_no_show'),
                          ZadColors.danger
                        ),
                    };
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.14),
                          child: Text(
                            '×${c.qtyClaimed}',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        title: Text(
                          c.listingTitle,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${c.restaurantName} • #${c.claimCode} • ${fmt.format(c.claimedAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: color.withValues(alpha: 0.12),
                          label: Text(
                            label,
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
            ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: controller.notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final n = controller.notifications[i];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: ZadColors.primaryLight,
                      child: Icon(Icons.notifications_active_outlined,
                          color: ZadColors.primary),
                    ),
                    title: Text(
                      n.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${n.body}\n${fmt.format(n.createdAt)}'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
