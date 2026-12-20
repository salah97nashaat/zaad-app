import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import 'campaign_detail_screen.dart';

class CampaignsHubScreen extends StatefulWidget {
  final AppController controller;
  const CampaignsHubScreen({super.key, required this.controller});

  @override
  State<CampaignsHubScreen> createState() => _CampaignsHubScreenState();
}

class _CampaignsHubScreenState extends State<CampaignsHubScreen> {
  String _filter = 'all'; // all | urgent | restaurantMeals | familyNeed | project | completed

  List<CharityCampaign> _filteredCampaigns() {
    final all = List<CharityCampaign>.from(widget.controller.campaigns);
    all.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      if (a.isUrgent != b.isUrgent) return a.isUrgent ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return all.where((c) {
      if (_filter == 'urgent') return c.isUrgent && !c.isCompleted;
      if (_filter == 'completed') return c.isCompleted;
      if (_filter == 'restaurantMeals') {
        return c.type == CampaignType.restaurantMeals;
      }
      if (_filter == 'familyNeed') return c.type == CampaignType.familyNeed;
      if (_filter == 'project') return c.type == CampaignType.project;
      return true;
    }).toList();
  }

  Future<void> _shareOnWhatsApp(CharityCampaign c, AppStrings s) async {
    final text =
        '🌿 حالة ${c.caseCode} في تطبيق «زاد»: ${c.title}\n'
        '📊 اكتمل ${c.progressPercent}% (${c.raisedAmount.toStringAsFixed(0)} من ${c.targetAmount.toStringAsFixed(0)} ${c.currency})\n'
        '⚡ المتبقي للإغلاق: ${c.remainingAmount.toStringAsFixed(0)} ${c.currency} فقط!\n'
        'ساهم ولو بـ 50 ${c.currency} عبر تطبيق زاد 💚';
    await Clipboard.setData(ClipboardData(text: text));
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('campaign_copied_share'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final items = _filteredCampaigns();
        final myContribs = widget.controller.myCampaignContributions;
        final confirmedTotal = myContribs
            .where((cc) => cc.status == IbanDonationStatus.confirmed)
            .fold<double>(0, (sum, cc) => sum + cc.amount);
        final supportedCaseIds = myContribs
            .where((cc) => cc.status == IbanDonationStatus.confirmed)
            .map((cc) => cc.campaignId)
            .toSet();
        final fmt = DateFormat('dd/MM/yyyy HH:mm');

        final filters = [
          ('all', s.t('filter_all')),
          ('urgent', '🔴 ${s.t('campaign_urgent')}'),
          ('restaurantMeals', '🍽️ ${s.t('campaign_type_meals')}'),
          ('familyNeed', '🏠 ${s.t('campaign_type_family')}'),
          ('project', '📦 ${s.t('campaign_type_project')}'),
          ('completed', '✓ ${s.t('campaign_completed')}'),
        ];

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(s.t('campaigns_hub_title')),
              bottom: TabBar(
                tabs: [
                  Tab(text: s.t('campaigns_tab')),
                  Tab(text: s.t('my_impact_tab')),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // Tab 1: Active & Completed Campaigns with Pinned Compact Filters
                Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: ZadColors.surface,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: filters.map((f) {
                          final (key, label) = f;
                          final selected = _filter == key;
                          return ChoiceChip(
                            showCheckmark: false,
                            visualDensity: const VisualDensity(
                              horizontal: -3,
                              vertical: -4,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            labelPadding:
                                const EdgeInsets.symmetric(horizontal: 2),
                            label: Text(label),
                            selected: selected,
                            selectedColor: ZadColors.primary,
                            backgroundColor: ZadColors.background,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : ZadColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                            onSelected: (_) => setState(() => _filter = key),
                          );
                        }).toList(),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: widget.controller.refreshAll,
                        child: ListView(
                          padding: const EdgeInsets.all(14),
                          children: items.map((c) {
                            final contributors = widget.controller
                                .confirmedContributorsFor(c.id);
                            final pendingCount = widget.controller
                                .pendingTransfersCountFor(c.id);
                            return _CampaignCard(
                              campaign: c,
                              contributorsCount: contributors.length,
                              pendingCount: pendingCount,
                              onShare: () => _shareOnWhatsApp(c, s),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CampaignDetailScreen(
                                    controller: widget.controller,
                                    campaignId: c.id,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),

                // Tab 2: My Impact, Contributions & Proof of Completion
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            color: ZadColors.primaryLight,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Text(
                                    confirmedTotal.toStringAsFixed(0),
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: ZadColors.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.t('total_donated_impact'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Card(
                            color: ZadColors.accentLight,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Text(
                                    '${supportedCaseIds.length}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: ZadColors.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.t('cases_supported'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Show Proof of Completion for completed cases this user supported
                    ...widget.controller.campaigns
                        .where((c) =>
                            supportedCaseIds.contains(c.id) &&
                            (c.proofNote?.isNotEmpty == true ||
                                c.proofImagePath != null))
                        .map(
                          (c) => Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: ZadColors.primaryLight,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '✅ ${s.t('proof_of_completion')} (${c.caseCode})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: ZadColors.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(c.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  if (c.proofNote?.isNotEmpty == true) ...[
                                    const SizedBox(height: 4),
                                    Text(c.proofNote!),
                                  ],
                                  if (c.proofImagePath != null &&
                                      File(c.proofImagePath!).existsSync()) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.file(
                                        File(c.proofImagePath!),
                                        height: 140,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    if (myContribs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(36),
                        child: Center(
                          child: Text(
                            s.t('no_contributors_yet'),
                            style:
                                const TextStyle(color: ZadColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      ...myContribs.map((cc) {
                        final (label, color) = switch (cc.status) {
                          IbanDonationStatus.pending => (
                              s.t('iban_pending'),
                              ZadColors.accent
                            ),
                          IbanDonationStatus.confirmed => (
                              s.t('campaign_completed'),
                              ZadColors.success
                            ),
                          IbanDonationStatus.rejected => (
                              s.t('iban_rejected'),
                              ZadColors.danger
                            ),
                        };
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${cc.campaignCaseCode} • ${cc.campaignTitle}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${cc.amount.toStringAsFixed(0)} ${cc.currency} • ${cc.isAnonymous ? s.t('anonymous_donor_label') : cc.donorName}\n${fmt.format(cc.createdAt)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            isThreeLine: true,
                            trailing: Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: color.withValues(alpha: 0.14),
                              label: Text(
                                label,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CampaignDetailScreen(
                                  controller: widget.controller,
                                  campaignId: cc.campaignId,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CampaignCard extends StatelessWidget {
  final CharityCampaign campaign;
  final int contributorsCount;
  final int pendingCount;
  final VoidCallback onShare;
  final VoidCallback onTap;

  const _CampaignCard({
    required this.campaign,
    required this.contributorsCount,
    required this.pendingCount,
    required this.onShare,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final (typeIcon, typeLabel) = switch (campaign.type) {
      CampaignType.restaurantMeals => ('🍽️', s.t('campaign_type_meals')),
      CampaignType.familyNeed => ('🏠', s.t('campaign_type_family')),
      CampaignType.project => ('📦', s.t('campaign_type_project')),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: ZadColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$typeIcon ${campaign.caseCode} • $typeLabel',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        color: ZadColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (campaign.isUrgent && !campaign.isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: ZadColors.dangerLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '🔴 ${s.t('campaign_urgent')}',
                        style: const TextStyle(
                          color: ZadColors.danger,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (campaign.isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: ZadColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        s.t('campaign_completed'),
                        style: const TextStyle(
                          color: ZadColors.success,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.share_outlined,
                        color: ZadColors.primary, size: 20),
                    tooltip: s.t('share_whatsapp'),
                    onPressed: onShare,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                campaign.title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                campaign.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ZadColors.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${s.t('campaign_raised')} ${campaign.raisedAmount.toStringAsFixed(0)} ${s.t('campaign_of')} ${campaign.targetAmount.toStringAsFixed(0)} ${campaign.currency}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: ZadColors.primaryDark,
                    ),
                  ),
                  Text(
                    '${campaign.progressPercent}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: campaign.isCompleted
                          ? ZadColors.success
                          : ZadColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: campaign.progress,
                  minHeight: 11,
                  backgroundColor: ZadColors.background,
                  color: campaign.isCompleted
                      ? ZadColors.success
                      : ZadColors.primary,
                ),
              ),
              if (pendingCount > 0 && !campaign.isCompleted) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.hourglass_top_rounded,
                        size: 14, color: ZadColors.accent),
                    const SizedBox(width: 4),
                    Text(
                      '${s.t('pending_transfers_note')} ($pendingCount)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ZadColors.accent,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '💚 $contributorsCount ${s.t('contributors_count')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (!campaign.isCompleted)
                    Text(
                      '${s.t('campaign_remaining')}: ${campaign.remainingAmount.toStringAsFixed(0)} ${campaign.currency}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: ZadColors.accent,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
