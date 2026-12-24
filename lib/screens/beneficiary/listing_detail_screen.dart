import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class ListingDetailScreen extends StatefulWidget {
  final AppController controller;
  final FoodListing listing;
  const ListingDetailScreen({
    super.key,
    required this.controller,
    required this.listing,
  });

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  int _qty = 1;
  final _qtyCtrl = TextEditingController(text: '1');
  bool _submitting = false;

  int get _maxAllowed {
    final rem = widget.listing.remainingQty;
    final cap = widget.listing.maxPerClaim;
    if (cap == null) return max(1, rem);
    return max(1, min(rem, cap));
  }

  void _setQty(int val) {
    final clamped = val.clamp(1, _maxAllowed);
    setState(() {
      _qty = clamped;
      _qtyCtrl.text = '$clamped';
    });
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMaps() async {
    final l = widget.listing;
    final isDefaultFallback =
        (l.lat - AppConfig.defaultLat).abs() < 0.0005 &&
        (l.lng - AppConfig.defaultLng).abs() < 0.0005;
    final query = isDefaultFallback &&
            (l.restaurantAddress.trim().isNotEmpty ||
                l.restaurantDistrict.trim().isNotEmpty)
        ? Uri.encodeComponent(
            '${l.restaurantName}, ${l.restaurantAddress}, ${l.restaurantDistrict}',
          )
        : '${l.lat},${l.lng}';
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$query',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String _buildShareMessage(AppStrings s) {
    final l = widget.listing;
    final timeFmt = DateFormat('HH:mm');
    final qty = formatListingRemaining(l, s);
    return '🌿 ${s.t('app_name')}\n'
        '🍽️ ${l.title}\n'
        '🏪 ${l.restaurantName} (${l.restaurantDistrict})\n'
        '📦 $qty\n'
        '🕒 ${timeFmt.format(l.pickupStart)} - ${timeFmt.format(l.pickupEnd)}\n\n'
        '📱 iOS: https://apps.apple.com/app/id6849937896\n'
        '🤖 Android: https://play.google.com/store/apps/details?id=com.zaad27.app';
  }

  Future<void> _shareMeal() async {
    final s = AppStrings.of(context);
    final text = _buildShareMessage(s);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('share_meal'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D9E53),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(
                    'https://wa.me/?text=${Uri.encodeComponent(text)}',
                  );
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.chat_rounded),
                label: Text(s.t('share_meal_whatsapp')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(s.t('meal_copied_share')),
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

  Future<void> _confirmAndClaim(int amount) async {
    final s = AppStrings.of(context);
    if (widget.controller.isGuest || widget.controller.currentUser == null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.t('register')),
          content: Text(s.t('guest_must_register')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('cancel_btn')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
                widget.controller.exitGuestMode();
              },
              child: Text(s.t('register')),
            ),
          ],
        ),
      );
      return;
    }
    final timeFmt = DateFormat('HH:mm');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded,
                color: ZadColors.primary),
            const SizedBox(width: 8),
            Text(s.t('confirm_booking_title')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.listing.title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text('🍽️ ${widget.listing.restaurantName}'),
            Text(
              '📦 ${formatClaimQty(amount, widget.listing.unit, s)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: ZadColors.primaryDark,
              ),
            ),
            Text(
              '🕒 ${timeFmt.format(widget.listing.pickupStart)} - ${timeFmt.format(widget.listing.pickupEnd)}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Text(
              s.t('confirm_booking_body'),
              style: const TextStyle(
                fontSize: 12.5,
                color: ZadColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('cancel_btn')),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(140, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.verified_rounded, size: 18),
            label: Text(s.t('confirm_booking_btn')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _claim(amount);
    }
  }

  Future<void> _claim(int amount) async {
    final s = AppStrings.of(context);
    setState(() => _submitting = true);
    try {
      await widget.controller.claimListing(widget.listing.id, amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('success_claimed')),
          backgroundColor: ZadColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, s)),
          backgroundColor: ZadColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _report() async {
    final s = AppStrings.of(context);
    final reasonCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('report_issue')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(labelText: s.t('report_issue')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: detailsCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: s.t('listing_desc')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('skip')),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              await widget.controller.submitReport(
                listingId: widget.listing.id,
                listingTitle: widget.listing.title,
                reason: reasonCtrl.text.trim(),
                details: detailsCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(s.t('submit_request')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final timeFmt = DateFormat('HH:mm');
    final isWhole = widget.listing.isWholeBatch;
    final quickOptions = [1, 3, 5, 7, 10, 20]
        .where((n) => n < _maxAllowed)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.listing.restaurantName),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, color: ZadColors.primary),
            tooltip: s.t('share_meal'),
            onPressed: _shareMeal,
          ),
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: s.t('report_issue'),
            onPressed: _report,
          ),
        ],
      ),
      body: ListView(
        children: [
          FoodVisualBanner(listing: widget.listing, height: 220),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      backgroundColor: ZadColors.primaryLight,
                      label: Text(
                        '✓ ${s.t('verified_partner')}',
                        style: const TextStyle(
                          color: ZadColors.primaryDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Chip(
                      backgroundColor: ZadColors.accentLight,
                      label: Text(
                        formatListingRemaining(widget.listing, s),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.listing.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.listing.description,
                  style: const TextStyle(
                    color: ZadColors.textSecondary,
                    height: 1.6,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.listing.allergens.isNotEmpty)
                  _infoTile(
                    Icons.warning_amber_rounded,
                    s.t('allergens'),
                    widget.listing.allergens,
                    ZadColors.accent,
                  ),
                _infoTile(
                  Icons.access_time_filled_rounded,
                  s.t('pickup_window'),
                  '${timeFmt.format(widget.listing.pickupStart)} - ${timeFmt.format(widget.listing.pickupEnd)} (${formatCountdown(widget.listing.expiresAt, s)})',
                  ZadColors.primary,
                ),
                _infoTile(
                  Icons.place_rounded,
                  s.t('restaurant_location'),
                  '${widget.listing.restaurantAddress} — ${widget.listing.restaurantDistrict}',
                  ZadColors.primaryDark,
                  trailing: TextButton.icon(
                    onPressed: _openMaps,
                    icon: const Icon(Icons.directions_rounded, size: 18),
                    label: Text(s.t('open_maps')),
                  ),
                ),
                const SizedBox(height: 14),
                if (!isWhole && _maxAllowed > 1)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${s.t('claim_custom_qty')} (${formatUnitName(widget.listing.unit, s)})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton.filledTonal(
                                onPressed: _qty > 1
                                    ? () => _setQty(_qty - 1)
                                    : null,
                                icon: const Icon(Icons.remove_rounded),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 84,
                                child: TextField(
                                  controller: _qtyCtrl,
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  decoration: const InputDecoration(
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 8),
                                  ),
                                  onChanged: (v) {
                                    final p = int.tryParse(v);
                                    if (p != null && p >= 1) {
                                      setState(() =>
                                          _qty = p.clamp(1, _maxAllowed));
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              IconButton.filledTonal(
                                onPressed: _qty < _maxAllowed
                                    ? () => _setQty(_qty + 1)
                                    : null,
                                icon: const Icon(Icons.add_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ...quickOptions.map(
                                (n) => ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text('$n'),
                                  selected: _qty == n,
                                  onSelected: (_) => _setQty(n),
                                ),
                              ),
                              ChoiceChip(
                                visualDensity: VisualDensity.compact,
                                selectedColor: ZadColors.accent,
                                labelStyle: TextStyle(
                                  color: _qty == _maxAllowed
                                      ? Colors.white
                                      : ZadColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                                label: Text(
                                    '${s.t('claim_full_qty')} ($_maxAllowed)'),
                                selected: _qty == _maxAllowed,
                                onSelected: (_) => _setQty(_maxAllowed),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: (_submitting || !widget.listing.isClaimable)
                      ? null
                      : () => _confirmAndClaim(isWhole ? 1 : _qty),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: Text(
                    _submitting
                        ? '...'
                        : isWhole
                            ? s.t('claim_full_qty')
                            : '${s.t('claim_now')} (${formatClaimQty(_qty, widget.listing.unit, s)})',
                  ),
                ),
                if (!isWhole &&
                    _maxAllowed > 1 &&
                    _qty != _maxAllowed &&
                    widget.listing.maxPerClaim == null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: (_submitting || !widget.listing.isClaimable)
                        ? null
                        : () => _confirmAndClaim(_maxAllowed),
                    icon: const Icon(Icons.all_inclusive_rounded),
                    label: Text(
                      '${s.t('claim_full_qty')} (${formatClaimQty(_maxAllowed, widget.listing.unit, s)})',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(
    IconData icon,
    String title,
    String body,
    Color color, {
    Widget? trailing,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        subtitle: Text(body),
        trailing: trailing,
      ),
    );
  }
}
