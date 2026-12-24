import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import '../shared/campaigns_hub_screen.dart';

class DonorDashboardScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onOpenPublish;
  final VoidCallback onOpenScanner;

  const DonorDashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenPublish,
    required this.onOpenScanner,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final rest = controller.donorRestaurant;
    final myListings = rest == null
        ? <FoodListing>[]
        : controller.listings
            .where((l) => l.restaurantId == rest.id)
            .toList();

    final todayPublished = myListings
        .where((l) => l.createdAt
            .isAfter(DateTime.now().subtract(const Duration(hours: 24))))
        .fold<int>(0, (sum, l) => sum + l.quantity);
    final todayRemaining = myListings
        .where((l) => l.isClaimable)
        .fold<int>(0, (sum, l) => sum + l.remainingQty);

    final langButton = PopupMenuButton<String>(
      onSelected: controller.setLanguage,
      tooltip: s.t('language'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: ZadColors.primaryLight,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded,
                size: 16, color: ZadColors.primary),
            const SizedBox(width: 4),
            Text(
              controller.languageCode.toUpperCase(),
              style: const TextStyle(
                color: ZadColors.primaryDark,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'ar', child: Text('العربية (AR)')),
        PopupMenuItem(value: 'tr', child: Text('Türkçe (TR)')),
        PopupMenuItem(value: 'en', child: Text('English (EN)')),
      ],
    );

    final donorActions = <Widget>[
      NotificationsBellButton(controller: controller),
      IconButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CampaignsHubScreen(controller: controller),
          ),
        ),
        icon: const Icon(Icons.volunteer_activism_rounded,
            color: ZadColors.accent),
        tooltip: s.t('campaigns_hub_title'),
      ),
      IconButton(
        onPressed: onOpenScanner,
        icon: const Icon(Icons.qr_code_scanner_rounded),
        tooltip: s.t('nav_scan'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        leadingWidth: s.isRtl ? 86 : null,
        leading: s.isRtl ? Center(child: langButton) : null,
        title: Text(rest?.name ?? s.t('nav_dashboard')),
        actions: s.isRtl ? donorActions : [...donorActions, langButton],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ZadColors.primary,
        foregroundColor: Colors.white,
        onPressed: onOpenPublish,
        icon: const Icon(Icons.add_rounded),
        label: Text(s.t('nav_publish')),
      ),
      body: RefreshIndicator(
        onRefresh: controller.refreshAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          children: [
            if (rest != null && !rest.isActive)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ZadColors.accentLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ZadColors.accent),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.hourglass_top_rounded,
                            color: ZadColors.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.t('donor_pending_banner'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D9E53),
                        minimumSize: const Size.fromHeight(42),
                      ),
                      onPressed: () => openAdminWhatsApp(context, controller),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(s.t('donor_whatsapp_approve_btn')),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: _statCard(
                    s.t('today_published'),
                    '$todayPublished',
                    Icons.restaurant_rounded,
                    ZadColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statCard(
                    s.t('portions_left'),
                    '$todayRemaining',
                    Icons.inventory_2_outlined,
                    ZadColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statCard(
                    s.t('total_rescued'),
                    '${rest?.totalMealsDonated ?? 0}',
                    Icons.volunteer_activism_rounded,
                    ZadColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              s.t('active_listings'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (myListings.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      s.t('no_listings'),
                      style: const TextStyle(color: ZadColors.textSecondary),
                    ),
                  ),
                ),
              )
            else
              ...myListings.map((l) {
                final pendingCount = controller.donorClaims
                    .where((c) =>
                        c.listingId == l.id &&
                        c.status == ClaimStatus.pending &&
                        c.pickupEnd.isAfter(DateTime.now()))
                    .length;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: l.isClaimable
                                  ? ZadColors.primaryLight
                                  : ZadColors.background,
                              label: Text(
                                '${l.remainingQty}/${l.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${s.t('ends_in')}: ${formatCountdown(l.expiresAt, s)}',
                          style: const TextStyle(
                            color: ZadColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        if (pendingCount > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: ZadColors.accentLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.hourglass_bottom_rounded,
                                    size: 16, color: ZadColors.accent),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '$pendingCount ${s.t('pending_pickups_badge')}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: ZadColors.primaryDark,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                  ),
                                  onPressed: onOpenScanner,
                                  icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 16),
                                  label: Text(
                                    s.t('open_qr_scanner_short'),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (l.isClaimable) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    foregroundColor: ZadColors.primaryDark,
                                    side: const BorderSide(
                                        color: ZadColors.primary),
                                  ),
                                  onPressed: () async {
                                    await controller.extendListing(l.id);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              s.t('extended_one_hour_ok')),
                                          backgroundColor: ZadColors.success,
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.more_time_rounded,
                                      size: 18),
                                  label: Text(
                                    s.t('extend_one_hour'),
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    foregroundColor: ZadColors.danger,
                                    side: const BorderSide(
                                        color: ZadColors.danger),
                                  ),
                                  onPressed: () =>
                                      controller.closeListing(l.id),
                                  icon: const Icon(Icons.check_circle_outline,
                                      size: 18),
                                  label: Text(
                                    s.t('close_listing'),
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: ZadColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
