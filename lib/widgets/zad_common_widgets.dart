import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config/app_config.dart';
import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../models/zad_models.dart';
import '../state/app_controller.dart';

/// Shows a sleek, non-intrusive bar ONLY in Local Sandbox Mode so the tester
/// can switch between Beneficiary, Proxy, Donor, and Admin in 1 tap.
class DemoRoleSwitcherBar extends StatelessWidget {
  final AppController controller;
  const DemoRoleSwitcherBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (!controller.isDemoMode) return const SizedBox.shrink();
    final s = AppStrings.of(context);
    final role = controller.currentUser?.role;

    return Container(
      width: double.infinity,
      color: ZadColors.primaryDark,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            const Icon(Icons.bolt_rounded, color: ZadColors.accent, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                s.t('sandbox_banner'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            PopupMenuButton<UserRole>(
              onSelected: (r) => controller.switchDemoRole(r),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _roleLabel(s, role),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down,
                        color: Colors.white, size: 18),
                  ],
                ),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: UserRole.beneficiary,
                  child: Text('🤲 ${s.t('role_beneficiary')}'),
                ),
                PopupMenuItem(
                  value: UserRole.proxy,
                  child: Text('🤝 ${s.t('role_proxy')}'),
                ),
                PopupMenuItem(
                  value: UserRole.donor,
                  child: Text('🍽️ ${s.t('role_donor')}'),
                ),
                PopupMenuItem(
                  value: UserRole.admin,
                  child: Text('🛡️ ${s.t('role_admin')}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _roleLabel(AppStrings s, UserRole? role) {
    return switch (role) {
      UserRole.beneficiary => s.t('role_beneficiary'),
      UserRole.proxy => s.t('role_proxy'),
      UserRole.donor => s.t('role_donor'),
      UserRole.admin => s.t('role_admin'),
      null => '',
    };
  }
}

/// Renders either a local picked photo, network photo, or a warm illustrated fallback.
class FoodVisualBanner extends StatelessWidget {
  final FoodListing listing;
  final double height;
  const FoodVisualBanner({
    super.key,
    required this.listing,
    this.height = 148,
  });

  @override
  Widget build(BuildContext context) {
    if (listing.imagePaths.isNotEmpty) {
      final path = listing.imagePaths.first;
      if (path.startsWith('http')) {
        return Image.network(
          path,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        );
      }
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
        );
      }
    }
    return _fallback();
  }

  Widget _fallback() {
    final IconData icon = switch (listing.category) {
      'bakery' => Icons.bakery_dining_rounded,
      'salads' => Icons.eco_rounded,
      'sweets' => Icons.cake_rounded,
      _ => Icons.restaurant_rounded,
    };
    const colors = [Color(0xFFF3B552), Color(0xFFD9822B)];

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -18,
            child: Icon(
              icon,
              size: 110,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 42, color: Colors.white),
                const SizedBox(height: 6),
                Text(
                  listing.restaurantName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String formatUnitName(String unit, AppStrings s) {
  return switch (unit) {
    'kg' => s.t('unit_kg'),
    'liter' => s.t('unit_liter'),
    'tray' => s.t('unit_tray'),
    'whole_batch' => s.t('unit_whole_batch'),
    _ => s.t('unit_portion'),
  };
}

String formatListingRemaining(FoodListing listing, AppStrings s) {
  if (listing.isWholeBatch) {
    return s.t('whole_batch_available');
  }
  return '${listing.remainingQty} ${formatUnitName(listing.unit, s)}';
}

String formatClaimQty(int qty, String unit, AppStrings s) {
  if (unit == 'whole_batch') {
    return s.t('unit_whole_batch');
  }
  return '$qty ${formatUnitName(unit, s)}';
}

String formatCountdown(DateTime target, AppStrings s) {
  final diff = target.toLocal().difference(DateTime.now());
  if (diff.isNegative) return s.t('expired');
  final h = diff.inHours;
  final m = diff.inMinutes % 60;
  if (h > 0) return '${h}h ${m}m';
  return '${m < 1 ? 1 : m}m';
}

String friendlyError(Object err, AppStrings s) {
  final msg = err.toString();
  if (msg.contains('PHONE_ALREADY_EXISTS')) return s.t('err_phone_exists');
  if (msg.contains('INVALID_PHONE')) return s.t('err_phone_short');
  if (msg.contains('PHONE_NOT_VERIFIED')) return s.t('err_phone_not_verified');
  if (msg.contains('DAILY_QUOTA_EXCEEDED')) return s.t('err_daily_quota');
  if (msg.contains('WEEKLY_QUOTA_EXCEEDED')) return s.t('err_quota');
  if (msg.contains('USER_SUSPENDED')) return s.t('err_suspended');
  if (msg.contains('USER_BANNED')) return s.t('err_banned');
  if (msg.contains('LISTING_UNAVAILABLE') ||
      msg.contains('INSUFFICIENT_QUANTITY')) {
    return s.t('err_unavailable');
  }
  if (msg.contains('INVALID_QR') ||
      msg.contains('NOT_YOUR_RESTAURANT') ||
      msg.contains('CLAIM_EXPIRED')) {
    return s.t('err_invalid_qr');
  }
  return msg.replaceFirst('Exception: ', '');
}

Future<void> confirmAndLogout(
  BuildContext context,
  AppController controller,
) async {
  final s = AppStrings.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.t('logout')),
      content: Text(s.t('logout_confirm')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(s.t('cancel_btn')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ZadColors.danger,
            minimumSize: const Size(110, 42),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(s.t('logout')),
        ),
      ],
    ),
  );
  if (ok == true) {
    await controller.logout();
  }
}

Future<void> openAdminWhatsApp(
  BuildContext context,
  AppController controller, {
  String? customMessage,
}) async {
  final raw = controller.ibanConfig.adminWhatsapp
      .replaceAll(RegExp(r'[^0-9]'), '');
  final adminWa = raw.isEmpty ? AppConfig.defaultAdminWhatsapp : raw;
  final user = controller.currentUser;
  final intro = customMessage ??
      (user != null
          ? 'السلام عليكم إدارة تطبيق زاد 🌿\nالاسم: ${user.name}\nالرقم: ${user.phone}\n'
          : 'السلام عليكم إدارة تطبيق زاد 🌿\n');
  final uri = Uri.parse(
    'https://wa.me/$adminWa?text=${Uri.encodeComponent(intro)}',
  );
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('WhatsApp: +$adminWa')),
    );
  }
}

Future<void> openShareAppSheet(BuildContext context) async {
  final s = AppStrings.of(context);
  final msg = s.t('share_app_message');
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.share_rounded, color: ZadColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.t('share_app_title'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              s.t('share_app_sub'),
              style: const TextStyle(
                fontSize: 12.5,
                color: ZadColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1D9E53),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse(
                  'https://wa.me/?text=${Uri.encodeComponent(msg)}',
                );
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.chat_rounded),
              label: Text(s.t('share_meal_whatsapp')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: msg));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(s.t('share_app_copied')),
                      backgroundColor: ZadColors.success,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded),
              label: Text(s.t('copy_share_text')),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Reusable live notification bell button with unread badge & sheet for all roles.
class NotificationsBellButton extends StatelessWidget {
  final AppController controller;
  const NotificationsBellButton({super.key, required this.controller});

  void _openSheet(BuildContext context) {
    final s = AppStrings.of(context);
    controller.refreshAll();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) => AnimatedBuilder(
            animation: controller,
            builder: (_, _) {
              final notifs = controller.notifications;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded,
                            color: ZadColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.t('notifications'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        if (controller.unreadNotificationsCount > 0)
                          TextButton(
                            onPressed: controller.markAllNotificationsRead,
                            child: Text(s.t('mark_all_read')),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: notifs.isEmpty
                        ? Center(
                            child: Text(
                              s.t('no_notifications'),
                              style: const TextStyle(
                                  color: ZadColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.all(14),
                            itemCount: notifs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final n = notifs[i];
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: n.isRead
                                      ? ZadColors.surface
                                      : ZadColors.primaryLight,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: ZadColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      n.body,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: ZadColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = controller.unreadNotificationsCount;
    return IconButton(
      onPressed: () => _openSheet(context),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(
          Icons.notifications_active_outlined,
          color: ZadColors.primary,
        ),
      ),
    );
  }
}
