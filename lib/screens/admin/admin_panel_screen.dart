import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../services/pdf_report_service.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import 'admin_campaigns_tab.dart';
import 'admin_directory_tab.dart';
import 'admin_pdf_reports_tab.dart';

class AdminPanelScreen extends StatefulWidget {
  final AppController controller;
  const AdminPanelScreen({super.key, required this.controller});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final _adminWaCtrl = TextEditingController();
  final _bcTitleCtrl = TextEditingController();
  final _bcBodyCtrl = TextEditingController();
  String _bcTarget = 'all'; // all | beneficiaries | donors
  bool _sendingBroadcast = false;

  String _auditSearch = '';
  String _auditStatusFilter = 'all';
  String _auditRoleFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadConfigs();
  }

  Future<void> _loadConfigs() async {
    final iban = widget.controller.ibanConfig;
    if (!mounted) return;
    _adminWaCtrl.text = iban.adminWhatsapp;
  }

  @override
  void dispose() {
    _adminWaCtrl.dispose();
    _bcTitleCtrl.dispose();
    _bcBodyCtrl.dispose();
    super.dispose();
  }

  void _openAdminNotificationsSheet(AppStrings s) {
    final fmt = DateFormat('dd/MM HH:mm');
    widget.controller.markAllNotificationsRead();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded,
                      color: ZadColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.t('admin_live_alerts'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: widget.controller.notifications.isEmpty
                  ? Center(
                      child: Text(
                        s.t('notifications'),
                        style: const TextStyle(color: ZadColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(14),
                      itemCount: widget.controller.notifications.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = widget.controller.notifications[i];
                        return Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: ZadColors.primaryLight,
                              child: Icon(Icons.bolt_rounded,
                                  color: ZadColors.primary),
                            ),
                            title: Text(
                              n.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              '${n.body}\n${fmt.format(n.createdAt)}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<FoodClaim> _filteredAuditClaims() {
    final q = _auditSearch.trim().toLowerCase();
    return widget.controller.allClaims.where((c) {
      if (_auditStatusFilter != 'all' && c.status.name != _auditStatusFilter) {
        return false;
      }
      if (_auditRoleFilter == 'beneficiary' &&
          c.recipientRole != UserRole.beneficiary) {
        return false;
      }
      if (_auditRoleFilter == 'proxy' && c.recipientRole != UserRole.proxy) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = c.restaurantName.toLowerCase().contains(q) ||
            c.listingTitle.toLowerCase().contains(q) ||
            c.recipientName.toLowerCase().contains(q) ||
            c.recipientPhone.toLowerCase().contains(q) ||
            c.claimCode.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final fmt = DateFormat('dd/MM/yyyy HH:mm');

    final totalMeals = widget.controller.restaurants
        .fold<int>(0, (sum, r) => sum + r.totalMealsDonated);
    final activeRestaurants =
        widget.controller.restaurants.where((r) => r.isActive).length;
    final pendingIban = widget.controller.allIbanDonations
        .where((d) => d.status == IbanDonationStatus.pending)
        .length;
    final pendingCampaignContribs = widget.controller.allCampaignContributions
        .where((cc) => cc.status == IbanDonationStatus.pending)
        .length;
    final openReports = widget.controller.reports
        .where((r) => r.status == ReportStatus.open)
        .length;
    final pendingProxyRequests = widget.controller.allUsers
        .where((u) => u.proxyApplicationPending)
        .toList();
    final unreadAdminAlerts = widget.controller.unreadNotificationsCount;

    final auditClaims = _filteredAuditClaims();
    final auditTotalUnits =
        auditClaims.fold<int>(0, (sum, c) => sum + c.qtyClaimed);

    return Column(
      children: [
        DemoRoleSwitcherBar(controller: widget.controller),
        Expanded(
          child: DefaultTabController(
            length: 6,
            child: Scaffold(
              appBar: AppBar(
                title: Text(s.t('admin_panel')),
                actions: [
                  IconButton(
                    tooltip: s.t('admin_live_alerts'),
                    onPressed: () => _openAdminNotificationsSheet(s),
                    icon: Badge(
                      isLabelVisible: unreadAdminAlerts > 0,
                      label: Text('$unreadAdminAlerts'),
                      child: const Icon(Icons.notifications_active_outlined),
                    ),
                  ),
                  IconButton(
                    tooltip: 'تحديث',
                    onPressed: () => widget.controller.refreshAll(),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  IconButton(
                    onPressed: () =>
                        confirmAndLogout(context, widget.controller),
                    icon: const Icon(Icons.logout_rounded),
                  ),
                ],
                bottom: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: s.t('admin_overview')),
                    Tab(text: s.t('admin_directory')),
                    Tab(text: s.t('admin_pdf_reports')),
                    Tab(
                      text: pendingCampaignContribs > 0
                          ? '${s.t('admin_campaigns')} ($pendingCampaignContribs)'
                          : s.t('admin_campaigns'),
                    ),
                    Tab(text: s.t('admin_audit')),
                    Tab(
                      text: (pendingIban + openReports) > 0
                          ? '${s.t('admin_iban')} (${pendingIban + openReports})'
                          : s.t('admin_iban'),
                    ),
                  ],
                ),
              ),
              body: TabBarView(
                children: [
                  // Tab 1: Overview, IBAN Config & Telegram
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.55,
                        children: [
                          _metric(s.t('total_rescued'), '$totalMeals',
                              ZadColors.primary, Icons.volunteer_activism),
                          _metric(s.t('role_donor'), '$activeRestaurants',
                              ZadColors.success, Icons.storefront_rounded),
                          _metric(s.t('admin_iban'), '$pendingIban',
                              ZadColors.accent, Icons.account_balance_rounded),
                          _metric(s.t('report_issue'), '$openReports',
                              ZadColors.danger, Icons.flag_outlined),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.chat_rounded,
                                      color: ZadColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      s.t('admin_whatsapp_label'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _adminWaCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  labelText: s.t('admin_whatsapp_label'),
                                  prefixIcon: const Icon(Icons.phone_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () async {
                                  final cleaned = _adminWaCtrl.text
                                      .trim()
                                      .replaceAll(RegExp(r'[^0-9]'), '');
                                  await widget.controller.saveIbanConfig(
                                    widget.controller.ibanConfig.copyWith(
                                      adminWhatsapp: cleaned.isEmpty
                                          ? '905342595593'
                                          : cleaned,
                                    ),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(s.t('save_changes')),
                                      backgroundColor: ZadColors.success,
                                    ),
                                  );
                                },
                                child: Text(s.t('save_changes')),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.campaign_rounded,
                                      color: ZadColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      s.t('admin_broadcast_title'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.t('admin_broadcast_sub'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: ZadColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ChoiceChip(
                                    label: Text(s.t('broadcast_target_all')),
                                    selected: _bcTarget == 'all',
                                    onSelected: (_) =>
                                        setState(() => _bcTarget = 'all'),
                                  ),
                                  ChoiceChip(
                                    label: Text(
                                        s.t('broadcast_target_beneficiaries')),
                                    selected: _bcTarget == 'beneficiaries',
                                    onSelected: (_) => setState(
                                        () => _bcTarget = 'beneficiaries'),
                                  ),
                                  ChoiceChip(
                                    label:
                                        Text(s.t('broadcast_target_donors')),
                                    selected: _bcTarget == 'donors',
                                    onSelected: (_) =>
                                        setState(() => _bcTarget = 'donors'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _bcTitleCtrl,
                                decoration: InputDecoration(
                                  labelText: s.t('broadcast_title_hint'),
                                  prefixIcon: const Icon(Icons.title_rounded),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _bcBodyCtrl,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  labelText: s.t('broadcast_body_hint'),
                                  prefixIcon:
                                      const Icon(Icons.message_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _sendingBroadcast
                                    ? null
                                    : () async {
                                        final title = _bcTitleCtrl.text.trim();
                                        final body = _bcBodyCtrl.text.trim();
                                        if (title.isEmpty || body.isEmpty) {
                                          return;
                                        }
                                        final roles = switch (_bcTarget) {
                                          'beneficiaries' => [
                                              'beneficiary',
                                              'proxy',
                                            ],
                                          'donors' => ['donor'],
                                          _ => [
                                              'beneficiary',
                                              'proxy',
                                              'donor',
                                            ],
                                        };
                                        setState(
                                            () => _sendingBroadcast = true);
                                        try {
                                          await widget.controller
                                              .sendBroadcastNotification(
                                            roles: roles,
                                            title: title,
                                            body: body,
                                          );
                                          _bcTitleCtrl.clear();
                                          _bcBodyCtrl.clear();
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  s.t('broadcast_sent_ok')),
                                              backgroundColor:
                                                  ZadColors.success,
                                            ),
                                          );
                                        } catch (e) {
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content:
                                                  Text(friendlyError(e, s)),
                                              backgroundColor: ZadColors.danger,
                                            ),
                                          );
                                        } finally {
                                          if (mounted) {
                                            setState(() =>
                                                _sendingBroadcast = false);
                                          }
                                        }
                                      },
                                icon: _sendingBroadcast
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded),
                                label: Text(s.t('broadcast_send_btn')),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (pendingProxyRequests.isNotEmpty) ...[
                        Card(
                          color: ZadColors.accentLight,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                        Icons.volunteer_activism_rounded,
                                        color: ZadColors.accent),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'طلبات الترقية لوسيط خير (${pendingProxyRequests.length})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ...pendingProxyRequests.map(
                                  (u) => Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '🤝 ${u.name}  •  📞 ${u.phone}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        if ((u.proxyApplicationNote ?? '')
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            '📝 ${u.proxyApplicationNote!}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: ZadColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    ZadColors.success,
                                                minimumSize:
                                                    const Size(120, 36),
                                              ),
                                              onPressed: () async {
                                                await widget.controller
                                                    .verifyProxy(
                                                        u.id, true, 70);
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                          'تمت ترقية ${u.name} إلى وسيط خير (70/أسبوع) ✓'),
                                                      backgroundColor:
                                                          ZadColors.success,
                                                    ),
                                                  );
                                                }
                                              },
                                              icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 16),
                                              label: const Text(
                                                'قبول وترقية لوسيط ✓',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(70, 36),
                                                foregroundColor:
                                                    ZadColors.danger,
                                                side: const BorderSide(
                                                    color: ZadColors.danger),
                                              ),
                                              onPressed: () => widget.controller
                                                  .verifyProxy(u.id, false, 7),
                                              child: const Text('رفض',
                                                  style:
                                                      TextStyle(fontSize: 12)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Tab 2: Separated Accounts Directory (Beneficiaries / Proxies / Philanthropists / Restaurants)
                  AdminDirectoryTab(controller: widget.controller),

                  // Tab 3: Weekly & Detailed PDF Reports Center
                  AdminPdfReportsTab(controller: widget.controller),

                  // Tab 4: Charity Campaigns Management
                  AdminCampaignsTab(controller: widget.controller),

                  // Tab 5: FULL AUDIT LOG with quick PDF export
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              onChanged: (v) =>
                                  setState(() => _auditSearch = v),
                              decoration: InputDecoration(
                                hintText: s.t('audit_search_hint'),
                                prefixIcon: const Icon(Icons.search_rounded),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ZadColors.primaryDark,
                              minimumSize: const Size(100, 50),
                            ),
                            onPressed: () => PdfReportService.exportAuditLogPdf(
                              claims: auditClaims,
                            ),
                            icon: const Icon(Icons.picture_as_pdf_rounded,
                                size: 18),
                            label: Text(s.t('export_pdf')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('all', s.t('filter_all'), true),
                            const SizedBox(width: 6),
                            _filterChip(
                                'pickedUp', s.t('status_picked_up'), true),
                            const SizedBox(width: 6),
                            _filterChip('pending', s.t('status_pending'), true),
                            const SizedBox(width: 6),
                            _filterChip(
                                'cancelled', s.t('status_cancelled'), true),
                            const SizedBox(width: 6),
                            _filterChip('noShow', s.t('status_no_show'), true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('all', s.t('filter_all'), false),
                            const SizedBox(width: 6),
                            _filterChip('beneficiary',
                                '🤲 ${s.t('role_beneficiary')}', false),
                            const SizedBox(width: 6),
                            _filterChip(
                                'proxy', '🤝 ${s.t('role_proxy')}', false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: ZadColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '📊 ${auditClaims.length} عملية  •  إجمالي الكميات: $auditTotalUnits',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: ZadColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...auditClaims.map((c) {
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
                        final isProxy = c.recipientRole == UserRole.proxy;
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
                                        '#${c.claimCode} • ${c.listingTitle}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor:
                                          color.withValues(alpha: 0.14),
                                      label: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '🍽️ ${c.restaurantName}  •  📦 ${formatClaimQty(c.qtyClaimed, c.unit, s)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: ZadColors.primaryDark,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: ZadColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${isProxy ? '🤝' : '🤲'} ${s.t('recipient_label')}: ${c.recipientName.isEmpty ? c.userId : c.recipientName} '
                                        '(${isProxy ? s.t('role_proxy') : s.t('role_beneficiary')}${c.recipientIsVerifiedProxy ? ' ✓' : ''})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      if (c.recipientPhone.isNotEmpty)
                                        Text(
                                          '📞 ${c.recipientPhone}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ZadColors.textSecondary,
                                          ),
                                        ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '🕒 ${s.t('claimed_at')}: ${fmt.format(c.claimedAt)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ZadColors.textSecondary,
                                        ),
                                      ),
                                      if (c.pickedUpAt != null)
                                        Text(
                                          '✅ ${s.t('picked_up_at')}: ${fmt.format(c.pickedUpAt!)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ZadColors.success,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (c.status == ClaimStatus.pending) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: ZadColors.success,
                                          minimumSize: const Size(110, 34),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12),
                                        ),
                                        onPressed: () async {
                                          try {
                                            await widget.controller
                                                .adminCompleteClaim(c.id);
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                      'تم قبول وتسليم الطلب بنجاح ✅'),
                                                  backgroundColor:
                                                      ZadColors.success,
                                                ),
                                              );
                                            }
                                          } catch (e) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                      friendlyError(e, s)),
                                                  backgroundColor:
                                                      ZadColors.danger,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        icon: const Icon(
                                            Icons.check_circle_outline,
                                            size: 15),
                                        label: const Text('قبول وتسليم ✓',
                                            style: TextStyle(fontSize: 11.5)),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(75, 34),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10),
                                          foregroundColor: ZadColors.danger,
                                          side: const BorderSide(
                                              color: ZadColors.danger),
                                        ),
                                        onPressed: () async {
                                          try {
                                            await widget.controller
                                                .adminCancelClaim(c.id);
                                          } catch (e) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                      friendlyError(e, s)),
                                                  backgroundColor:
                                                      ZadColors.danger,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: const Text('إلغاء',
                                            style: TextStyle(fontSize: 11.5)),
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

                  // Tab 6: IBAN Direct Donations & Reports Moderation
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        s.t('admin_iban'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      ...widget.controller.allIbanDonations.map((d) {
                        final (label, color) = switch (d.status) {
                          IbanDonationStatus.pending => (
                              s.t('iban_pending'),
                              ZadColors.accent
                            ),
                          IbanDonationStatus.confirmed => (
                              s.t('iban_confirmed'),
                              ZadColors.success
                            ),
                          IbanDonationStatus.rejected => (
                              s.t('iban_rejected'),
                              ZadColors.danger
                            ),
                        };
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${d.referenceCode} • ${d.totalAmount.toStringAsFixed(0)} ${d.currency}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                          color: ZadColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: s.t('copy_ref'),
                                      icon: const Icon(Icons.copy_rounded,
                                          size: 18),
                                      onPressed: () {
                                        Clipboard.setData(ClipboardData(
                                            text: d.referenceCode));
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(s.t('ref_copied'))),
                                        );
                                      },
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor:
                                          color.withValues(alpha: 0.14),
                                      label: Text(
                                        label,
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '🍽️ المختار: ${d.itemTitle} — العدد: ${formatClaimQty(d.quantity, d.unit, s)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '👤 ${d.donorName}${d.senderName.isNotEmpty ? ' (المحوّل: ${d.senderName})' : ''} • 🏪 ${d.restaurantName} • 📅 ${fmt.format(d.createdAt)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ZadColors.textSecondary,
                                  ),
                                ),
                                if (d.note.isNotEmpty)
                                  Text(
                                    '📝 ${d.note}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                if (d.receiptImagePath != null &&
                                    File(d.receiptImagePath!).existsSync()) ...[
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.file(
                                      File(d.receiptImagePath!),
                                      height: 110,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ],
                                if (d.status == IbanDonationStatus.pending) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () => widget.controller
                                              .confirmIbanDonation(d.id,
                                                  publish: true),
                                          icon: const Icon(Icons.check_rounded,
                                              size: 18),
                                          label: Text(
                                            s.t('confirm_and_publish'),
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(80, 48),
                                          foregroundColor: ZadColors.danger,
                                          side: const BorderSide(
                                              color: ZadColors.danger),
                                        ),
                                        onPressed: () => widget.controller
                                            .rejectIbanDonation(d.id),
                                        child: Text(s.t('reject')),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      Text(
                        s.t('report_issue'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      ...widget.controller.reports.map(
                        (rep) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: Icon(
                              Icons.flag_rounded,
                              color: rep.status == ReportStatus.open
                                  ? ZadColors.danger
                                  : ZadColors.success,
                            ),
                            title: Text(rep.reason,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${rep.listingTitle ?? ''} • ${rep.details}'),
                            trailing: rep.status == ReportStatus.open
                                ? TextButton(
                                    onPressed: () => widget.controller
                                        .resolveReport(rep.id),
                                    child: Text(s.t('resolve')),
                                  )
                                : const Icon(Icons.check_circle,
                                    color: ZadColors.success),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String key, String label, bool isStatus) {
    final selected =
        isStatus ? _auditStatusFilter == key : _auditRoleFilter == key;
    return ChoiceChip(
      visualDensity: VisualDensity.compact,
      label: Text(label),
      selected: selected,
      selectedColor: isStatus ? ZadColors.primary : ZadColors.accent,
      labelStyle: TextStyle(
        color: selected ? Colors.white : ZadColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() {
        if (isStatus) {
          _auditStatusFilter = key;
        } else {
          _auditRoleFilter = key;
        }
      }),
    );
  }

  Widget _metric(String label, String value, Color color, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: ZadColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
