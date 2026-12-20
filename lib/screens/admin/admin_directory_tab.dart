import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../services/pdf_report_service.dart';
import '../../state/app_controller.dart';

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
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(110, 36),
                          ),
                          onPressed: () => widget.controller
                              .setUserVerified(u.id, !u.isVerified),
                          icon: Icon(
                            u.isVerified
                                ? Icons.verified_rounded
                                : Icons.verified_outlined,
                            size: 16,
                          ),
                          label: Text(
                            u.isVerified
                                ? s.t('unverify_account')
                                : (!u.phoneVerified
                                    ? s.t('confirm_phone_and_verify')
                                    : s.t('verify_account')),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                          backgroundColor: u.isVerified
                              ? ZadColors.primaryLight
                              : ZadColors.accentLight,
                          label: Text(u.isVerified
                              ? '✓ ${u.weeklyQuota}/w'
                              : 'Pending'),
                        ),
                      ],
                    ),
                    Text(
                      '📞 ${u.phone}${!u.phoneVerified ? '  •  ⏳ الكود: ${u.phoneVerificationCode}' : ''}',
                      style: const TextStyle(
                          fontSize: 12.5, color: ZadColors.textSecondary),
                    ),
                    if (u.proxyApplicationNote != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(u.proxyApplicationNote!,
                            style: const TextStyle(fontSize: 13)),
                      ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton(
                        onPressed: () => widget.controller.verifyProxy(
                          u.id,
                          !u.isVerified,
                          u.isVerified ? 7 : 70,
                        ),
                        child: Text(
                          u.isVerified ? s.t('suspend') : s.t('verify_proxy'),
                        ),
                      ),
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
