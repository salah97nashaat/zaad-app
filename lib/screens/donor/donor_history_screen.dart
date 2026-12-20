import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class DonorHistoryScreen extends StatelessWidget {
  final AppController controller;
  const DonorHistoryScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final rest = controller.donorRestaurant;
    final myListings = rest == null
        ? <FoodListing>[]
        : controller.listings.where((l) => l.restaurantId == rest.id).toList();
    final claims = controller.donorClaims;
    final pickedUpClaims =
        claims.where((c) => c.status == ClaimStatus.pickedUp).toList();
    final totalPublishedUnits =
        myListings.fold<int>(0, (sum, l) => sum + l.quantity);
    final fmt = DateFormat('dd/MM/yyyy HH:mm');

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('donor_history_title')),
          bottom: TabBar(
            tabs: [
              Tab(text: s.t('published_history')),
              Tab(text: s.t('delivered_claims')),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: _summaryTile(
                      s.t('total_rescued'),
                      '${rest?.totalMealsDonated ?? 0}',
                      ZadColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _summaryTile(
                      s.t('published_history'),
                      '${myListings.length} ($totalPublishedUnits)',
                      ZadColors.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _summaryTile(
                      s.t('delivered_claims'),
                      '${pickedUpClaims.length}',
                      ZadColors.success,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  // Tab 1: All published listings with dates & quantities
                  ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: myListings.length,
                    itemBuilder: (_, i) {
                      final l = myListings[i];
                      final claimedCount = l.quantity - l.remainingQty;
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
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor:
                                        l.type == ListingType.suspended
                                            ? ZadColors.accentLight
                                            : ZadColors.primaryLight,
                                    label: Text(
                                      l.type == ListingType.suspended
                                          ? s.t('suspended_badge')
                                          : s.t('free_badge'),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '📅 ${fmt.format(l.createdAt)}',
                                style: const TextStyle(
                                  color: ZadColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '📦 ${formatClaimQty(l.quantity, l.unit, s)}  •  ✓ $claimedCount / ${l.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: ZadColors.primaryDark,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  // Tab 2: Completed & pending handovers (STRICTLY ANONYMOUS for donor!)
                  ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: claims.length,
                    itemBuilder: (_, i) {
                      final c = claims[i];
                      final (statusLabel, color) = switch (c.status) {
                        ClaimStatus.pickedUp => (
                            s.t('status_picked_up'),
                            ZadColors.success
                          ),
                        ClaimStatus.pending => (
                            s.t('status_pending'),
                            ZadColors.accent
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
                            child: Icon(
                              c.recipientRole == UserRole.proxy
                                  ? Icons.volunteer_activism_rounded
                                  : Icons.qr_code_2_rounded,
                              color: color,
                            ),
                          ),
                          title: Text(
                            '#${c.claimCode} • ${c.listingTitle}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${formatClaimQty(c.qtyClaimed, c.unit, s)}\n'
                            '${s.t('claimed_at')}: ${fmt.format(c.claimedAt)}'
                            '${c.pickedUpAt != null ? '\n${s.t('picked_up_at')}: ${fmt.format(c.pickedUpAt!)}' : ''}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          isThreeLine: true,
                          trailing: Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: color.withValues(alpha: 0.12),
                            label: Text(
                              statusLabel,
                              style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryTile(String label, String val, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          children: [
            Text(
              val,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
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
