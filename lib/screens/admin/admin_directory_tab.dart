import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../services/pdf_report_service.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class AdminDirectoryTab extends StatefulWidget {
  final AppController controller;
  const AdminDirectoryTab({super.key, required this.controller});

  @override
  State<AdminDirectoryTab> createState() => _AdminDirectoryTabState();
}

class _AdminDirectoryTabState extends State<AdminDirectoryTab> {
  String _section = 'beneficiaries'; // beneficiaries | proxies | philanthropists | restaurants
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _search.trim().toLowerCase();

    final beneficiaries = widget.controller.allUsers
        .where((u) =>
            u.role == UserRole.beneficiary &&
            (q.isEmpty ||
                u.name.toLowerCase().contains(q) ||
                u.phone.toLowerCase().contains(q) ||
                u.district.toLowerCase().contains(q)))
        .toList();

    final proxies = widget.controller.allUsers
        .where((u) =>
            (u.role == UserRole.proxy || u.proxyApplicationPending) &&
            (q.isEmpty ||
                u.name.toLowerCase().contains(q) ||
                u.phone.toLowerCase().contains(q) ||
                u.district.toLowerCase().contains(q)))
        .toList();

    final restaurants = widget.controller.restaurants
        .where((r) =>
            q.isEmpty ||
            r.name.toLowerCase().contains(q) ||
            r.district.toLowerCase().contains(q) ||
            r.address.toLowerCase().contains(q))
        .toList();

    // Aggregate Philanthropists (everyone who contributed via Campaigns or IBAN)
    final philanMap = <String, _PhilanSummary>{};
    for (final cc in widget.controller.allCampaignContributions) {
      final entry = philanMap.putIfAbsent(
        cc.donorUserId,
        () => _PhilanSummary(
          userId: cc.donorUserId,
          name: cc.donorName,
          role: cc.donorRole,
          currency: cc.currency,
          lastDate: cc.createdAt,
        ),
      );
      entry.count++;
      if (cc.status == IbanDonationStatus.confirmed) {
        entry.confirmedTotal += cc.amount;
      } else if (cc.status == IbanDonationStatus.pending) {
        entry.pendingTotal += cc.amount;
      }
      if (cc.createdAt.isAfter(entry.lastDate)) entry.lastDate = cc.createdAt;
    }
    for (final d in widget.controller.allIbanDonations) {
      final entry = philanMap.putIfAbsent(
        d.donorUserId,
        () => _PhilanSummary(
          userId: d.donorUserId,
          name: d.donorName,
          role: d.donorRole,
          currency: d.currency,
          lastDate: d.createdAt,
        ),
      );
      entry.count++;
      if (d.status == IbanDonationStatus.confirmed) {
        entry.confirmedTotal += d.totalAmount;
      } else if (d.status == IbanDonationStatus.pending) {
        entry.pendingTotal += d.totalAmount;
      }
      if (d.createdAt.isAfter(entry.lastDate)) entry.lastDate = d.createdAt;
    }
    final philanthropists = philanMap.values
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => b.confirmedTotal.compareTo(a.confirmedTotal));

    final fmt = DateFormat('dd/MM/yyyy');

    return RefreshIndicator(
      onRefresh: widget.controller.refreshAll,
      child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _sectionChip(
                'beneficiaries',
                '🤲 ${s.t('role_beneficiary')} (${beneficiaries.length})',
              ),
              const SizedBox(width: 8),
              _sectionChip(
                'proxies',
                '🤝 ${s.t('role_proxy')} (${proxies.length})',
              ),
              const SizedBox(width: 8),
              _sectionChip(
                'philanthropists',
                '💚 ${s.t('philanthropists_label')} (${philanthropists.length})',
              ),
              const SizedBox(width: 8),
              _sectionChip(
                'restaurants',
                '🍽️ ${s.t('role_donor')} (${restaurants.length})',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  hintText: s.t('search_hint'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ZadColors.primaryDark,
                minimumSize: const Size(110, 50),
              ),
              onPressed: () => _exportCurrentSectionPdf(),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(s.t('export_pdf')),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (_section == 'beneficiaries')
          ...beneficiaries.map((u) {
            final claimsCount = widget.controller.allClaims
                .where((c) => c.userId == u.id)
                .length;
            final pickedUpUnits = widget.controller.allClaims
                .where(
                    (c) => c.userId == u.id && c.status == ClaimStatus.pickedUp)
                .fold<int>(0, (sum, c) => sum + c.qtyClaimed);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${u.name}${u.isVerified ? ' ✓' : ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (u.isVerified)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: ZadColors.primaryLight,
                            label: Text(
                              s.t('verified_account'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '📞 ${u.phone}${u.district.isNotEmpty ? ' • 📍 ${u.district}' : ''}\n'
                      '${!u.phoneVerified ? '⏳ ${s.t('phone_pending_badge')} • الكود: ${u.phoneVerificationCode}\n' : ''}'
                      'الحد الأسبوعي: ${u.weeklyQuota} • الحجوزات: $claimsCount • المستلم: $pickedUpUnits • الثقة: ${u.trustScore}%',
                      style: const TextStyle(
                        fontSize: 12,
                        color: ZadColors.textSecondary,
                      ),
                    ),
                    if (u.proxyApplicationPending) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ZadColors.accentLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '⏳ طلب ترقية إلى وسيط خير قيد المراجعة:',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                            if ((u.proxyApplicationNote ?? '').isNotEmpty)
                              Text(
                                u.proxyApplicationNote!,
                                style: const TextStyle(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ZadColors.primary,
                            minimumSize: const Size(95, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () =>
                              widget.controller.verifyProxy(u.id, true, 70),
                          icon: const Icon(Icons.volunteer_activism_rounded,
                              size: 15),
                          label: Text(
                            u.proxyApplicationPending
                                ? 'قبول وترقية لوسيط ✓'
                                : 'ترقية لوسيط',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        if (u.proxyApplicationPending)
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(65, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              foregroundColor: ZadColors.danger,
                              side: const BorderSide(color: ZadColors.danger),
                            ),
                            onPressed: () =>
                                widget.controller.verifyProxy(u.id, false, 7),
                            child: const Text('رفض الطلب',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => _showEditQuotaDialog(u),
                          icon: const Icon(Icons.tune_rounded, size: 15),
                          label: const Text('تعديل الحد',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: ZadColors.primaryDark,
                          ),
                          onPressed: () => _showAdminClaimDialog(u),
                          icon: const Icon(Icons.restaurant_menu_rounded,
                              size: 15),
                          label: const Text('قبول وجبة له',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => widget.controller
                              .setUserVerified(u.id, !u.isVerified),
                          icon: Icon(
                            u.isVerified
                                ? Icons.verified_rounded
                                : Icons.verified_outlined,
                            size: 15,
                          ),
                          label: Text(
                            u.isVerified
                                ? s.t('unverify_account')
                                : (!u.phoneVerified
                                    ? s.t('confirm_phone_and_verify')
                                    : s.t('verify_account')),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              widget.controller.toggleBanUser(u.id, !u.isBanned),
                          child: Text(
                            u.isBanned ? s.t('unban_user') : s.t('ban_user'),
                            style: TextStyle(
                              color: u.isBanned
                                  ? ZadColors.success
                                  : ZadColors.danger,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

        if (_section == 'proxies')
          ...proxies.map(
            (u) => Card(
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
                            '${u.name} (${u.district})',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: (!u.proxyApplicationPending &&
                                  u.isVerified &&
                                  u.role == UserRole.proxy)
                              ? ZadColors.primaryLight
                              : ZadColors.accentLight,
                          label: Text(
                            u.proxyApplicationPending
                                ? '⏳ طلب ترقية'
                                : (u.isVerified
                                    ? '✓ ${u.weeklyQuota}/w'
                                    : 'Pending'),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '📞 ${u.phone} • الحد الأسبوعي: ${u.weeklyQuota}${!u.phoneVerified ? '  •  ⏳ الكود: ${u.phoneVerificationCode}' : ''}',
                      style: const TextStyle(
                          fontSize: 12.5, color: ZadColors.textSecondary),
                    ),
                    if (u.proxyApplicationPending) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ZadColors.accentLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '⏳ طلب ترقية إلى وسيط خير قيد المراجعة:',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                            if ((u.proxyApplicationNote ?? '').isNotEmpty)
                              Text(
                                u.proxyApplicationNote!,
                                style: const TextStyle(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                    ] else if ((u.proxyApplicationNote ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(u.proxyApplicationNote!,
                            style: const TextStyle(fontSize: 13)),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        if (u.proxyApplicationPending ||
                            !u.isVerified ||
                            u.role != UserRole.proxy) ...[
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ZadColors.success,
                              minimumSize: const Size(110, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            onPressed: () =>
                                widget.controller.verifyProxy(u.id, true, 70),
                            icon: const Icon(Icons.check_rounded, size: 15),
                            label: const Text(
                              'قبول وترقية لوسيط ✓',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                          if (u.proxyApplicationPending)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(65, 34),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                foregroundColor: ZadColors.danger,
                                side: const BorderSide(color: ZadColors.danger),
                              ),
                              onPressed: () =>
                                  widget.controller.verifyProxy(u.id, false, 7),
                              child: const Text('رفض الطلب',
                                  style: TextStyle(fontSize: 11.5)),
                            ),
                        ] else
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ZadColors.danger,
                              minimumSize: const Size(85, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            onPressed: () =>
                                widget.controller.verifyProxy(u.id, false, 7),
                            child: Text(
                              s.t('suspend'),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => _showEditQuotaDialog(u),
                          icon: const Icon(Icons.tune_rounded, size: 15),
                          label: const Text('تعديل الحد',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(90, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: ZadColors.primaryDark,
                          ),
                          onPressed: () => _showAdminClaimDialog(u),
                          icon: const Icon(Icons.restaurant_menu_rounded,
                              size: 15),
                          label: const Text('قبول وجبة له',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

        if (_section == 'philanthropists')
          ...philanthropists.map(
            (p) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: ZadColors.primaryLight,
                  child: Icon(Icons.volunteer_activism_rounded,
                      color: ZadColors.primary),
                ),
                title: Text(p.name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                  '${p.role.name} • عمليات التبرع: ${p.count} • آخر تبرع: ${fmt.format(p.lastDate)}'
                  '${p.pendingTotal > 0 ? '\n⏳ قيد المراجعة: ${p.pendingTotal.toStringAsFixed(0)} ${p.currency}' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Chip(
                  backgroundColor: ZadColors.primaryLight,
                  label: Text(
                    '${p.confirmedTotal.toStringAsFixed(0)} ${p.currency}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: ZadColors.primaryDark,
                    ),
                  ),
                ),
              ),
            ),
          ),

        if (_section == 'restaurants')
          ...restaurants.map((r) {
            final listCount = widget.controller.listings
                .where((l) => l.restaurantId == r.id)
                .length;
            final ownerMatches = widget.controller.allUsers
                .where((u) => u.id == r.userId)
                .toList();
            final owner = ownerMatches.isEmpty ? null : ownerMatches.first;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${r.name}${r.isActive ? ' ✓' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                  '📍 ${r.district} — ${r.address}\n'
                  '${owner != null ? '📞 ${owner.phone}${!owner.phoneVerified ? ' • ⏳ الكود: ${owner.phoneVerificationCode}' : ''}\n' : ''}'
                  'الإعلانات: $listCount • الوجبات المُنقذة: ${r.totalMealsDonated}',
                  style: const TextStyle(fontSize: 12),
                ),
                isThreeLine: true,
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        r.isActive ? ZadColors.danger : ZadColors.primary,
                  ),
                  onPressed: () =>
                      widget.controller.approveRestaurant(r.id, !r.isActive),
                  child: Text(r.isActive ? s.t('suspend') : s.t('approve')),
                ),
              ),
            );
          }),
      ],
    ),
    );
  }

  Future<void> _showEditQuotaDialog(ZadUser user) async {
    final s = AppStrings.of(context);
    final ctrl = TextEditingController(text: '${user.weeklyQuota}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل الحد الأسبوعي — ${user.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'الحد الأسبوعي (عدد الحصص)',
                prefixIcon: Icon(Icons.tune_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [7, 14, 21, 35, 70, 100]
                  .map(
                    (n) => ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('$n'),
                      onPressed: () => ctrl.text = '$n',
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('cancel_btn')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            onPressed: () async {
              final val = int.tryParse(ctrl.text.trim());
              if (val == null || val < 1) return;
              try {
                await widget.controller.setUserWeeklyQuota(user.id, val);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تم تحديث حد ${user.name} إلى $val حصة/أسبوع ✅'),
                      backgroundColor: ZadColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(friendlyError(e, s)),
                    backgroundColor: ZadColors.danger,
                  ),
                );
              }
            },
            child: Text(s.t('save_changes')),
          ),
        ],
      ),
    );
  }

  Future<void> _showAdminClaimDialog(ZadUser user) async {
    final s = AppStrings.of(context);
    final available =
        widget.controller.listings.where((l) => l.isClaimable).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد وجبات متاحة حالياً للحجز.'),
          backgroundColor: ZadColors.accent,
        ),
      );
      return;
    }

    FoodListing selected = available.first;
    int qty = 1;
    bool autoComplete = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('قبول وجبة نيابةً عن ${user.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'اختر الوجبة المتاحة'),
                items: available
                    .map(
                      (l) => DropdownMenuItem(
                        value: l.id,
                        child: Text(
                          '${l.title} — ${l.restaurantName} (${l.remainingQty})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  final match = available.firstWhere((l) => l.id == id);
                  setLocal(() {
                    selected = match;
                    if (qty > match.remainingQty) qty = match.remainingQty;
                  });
                },
              ),
              const SizedBox(height: 12),
              if (!selected.isWholeBatch)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الكمية:',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    Row(
                      children: [
                        IconButton(
                          onPressed:
                              qty > 1 ? () => setLocal(() => qty--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$qty',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        IconButton(
                          onPressed: qty < selected.remainingQty
                              ? () => setLocal(() => qty++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: autoComplete,
                activeThumbColor: ZadColors.primary,
                onChanged: (v) => setLocal(() => autoComplete = v),
                title: const Text(
                  'تأكيد الاستلام فوراً (بدل المطعم)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('cancel_btn')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
              onPressed: () async {
                try {
                  await widget.controller.adminClaimForUser(
                    targetUserId: user.id,
                    listingId: selected.id,
                    qty: selected.isWholeBatch ? 1 : qty,
                    autoComplete: autoComplete,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(autoComplete
                            ? 'تم قبول وتسليم الوجبة لـ ${user.name} ✅'
                            : 'تم حجز تذكرة الوجبة لـ ${user.name} 🎫'),
                        backgroundColor: ZadColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(friendlyError(e, s)),
                      backgroundColor: ZadColors.danger,
                    ),
                  );
                }
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionChip(String key, String label) {
    final selected = _section == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: ZadColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : ZadColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
      ),
      onSelected: (_) => setState(() => _section = key),
    );
  }

  Future<void> _exportCurrentSectionPdf() async {
    switch (_section) {
      case 'beneficiaries':
        await PdfReportService.exportBeneficiariesPdf(
          users: widget.controller.allUsers,
          claims: widget.controller.allClaims,
          proxiesOnly: false,
        );
      case 'proxies':
        await PdfReportService.exportBeneficiariesPdf(
          users: widget.controller.allUsers,
          claims: widget.controller.allClaims,
          proxiesOnly: true,
        );
      case 'philanthropists':
        await PdfReportService.exportPhilanthropistsPdf(
          campaignContributions: widget.controller.allCampaignContributions,
          ibanDonations: widget.controller.allIbanDonations,
        );
      case 'restaurants':
        await PdfReportService.exportRestaurantsPdf(
          restaurants: widget.controller.restaurants,
          listings: widget.controller.listings,
        );
    }
  }
}

class _PhilanSummary {
  final String userId;
  final String name;
  final UserRole role;
  final String currency;
  int count = 0;
  double confirmedTotal = 0;
  double pendingTotal = 0;
  DateTime lastDate;

  _PhilanSummary({
    required this.userId,
    required this.name,
    required this.role,
    required this.currency,
    required this.lastDate,
  });
}
