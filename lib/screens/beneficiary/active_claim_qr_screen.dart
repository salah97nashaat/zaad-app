import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class ActiveClaimQrScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onBrowseMeals;
  const ActiveClaimQrScreen({
    super.key,
    required this.controller,
    required this.onBrowseMeals,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final claims = controller.activePendingClaims;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          claims.length > 1
              ? '${s.t('active_tickets_count')} (${claims.length})'
              : s.t('secret_qr_title'),
        ),
      ),
      body: claims.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: const BoxDecoration(
                        color: ZadColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.qr_code_2_rounded,
                        size: 64,
                        color: ZadColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.t('no_active_claim'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: onBrowseMeals,
                      child: Text(s.t('browse_meals')),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ZadColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_outline_rounded,
                          color: ZadColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.t('privacy_note'),
                          style: const TextStyle(
                            color: ZadColors.primaryDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...List.generate(
                  claims.length,
                  (i) => _TicketCard(
                    claim: claims[i],
                    index: i + 1,
                    total: claims.length,
                    onCancel: () => controller.cancelClaim(claims[i].id),
                  ),
                ),
              ],
            ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  final FoodClaim claim;
  final int index;
  final int total;
  final VoidCallback onCancel;

  const _TicketCard({
    required this.claim,
    required this.index,
    required this.total,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (total > 1)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: ZadColors.accentLight,
                  label: Text(
                    '$index / $total • ${claim.restaurantName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
            Text(
              '#${claim.claimCode}',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ZadColors.primary,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${claim.listingTitle} (${formatClaimQty(claim.qtyClaimed, claim.unit, s)})',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '🍽️ ${claim.restaurantName} — ${claim.restaurantAddress}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ZadColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: ZadColors.primary.withValues(alpha: 0.25),
                  width: 1.5,
                ),
              ),
              child: QrImageView(
                data: claim.qrToken,
                version: QrVersions.auto,
                size: 196,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: ZadColors.primaryDark,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: ZadColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              s.t('backup_pin'),
              style: const TextStyle(
                fontSize: 12,
                color: ZadColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: ZadColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ZadColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${claim.shortPin.substring(0, 3)} - ${claim.shortPin.substring(3)}',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: s.t('copy_ref'),
                    icon: const Icon(Icons.copy_rounded,
                        size: 18, color: ZadColors.primary),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: claim.shortPin));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.t('ref_copied'))),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.timer_outlined,
                    color: ZadColors.accent, size: 18),
                const SizedBox(width: 6),
                Text(
                  '${s.t('ends_in')}: ${formatCountdown(claim.pickupEnd, s)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ZadColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () async {
                final uri = Uri.parse(
                  'https://www.google.com/maps/search/?api=1&query=${claim.lat},${claim.lng}',
                );
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.directions_rounded),
              label: Text('${s.t('open_maps')} — ${claim.restaurantName}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ZadColors.danger,
                side: const BorderSide(color: ZadColors.danger),
              ),
              onPressed: onCancel,
              icon: const Icon(Icons.cancel_outlined),
              label: Text(s.t('cancel_claim')),
            ),
          ],
        ),
      ),
    );
  }
}
