import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';

class AdminCampaignsTab extends StatefulWidget {
  final AppController controller;
  const AdminCampaignsTab({super.key, required this.controller});

  @override
  State<AdminCampaignsTab> createState() => _AdminCampaignsTabState();
}

class _AdminCampaignsTabState extends State<AdminCampaignsTab> {
  final _picker = ImagePicker();

  Future<void> _showCreateCampaignDialog(AppStrings s) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '30');
    final unitCtrl = TextEditingController(text: 'وجبة');
    var type = CampaignType.familyNeed;
    var isUrgent = false;
    String? restId = widget.controller.restaurants.isNotEmpty
        ? widget.controller.restaurants.first.id
        : null;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(s.t('create_campaign')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(labelText: s.t('listing_title')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: s.t('listing_desc')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<CampaignType>(
                  initialValue: type,
                  decoration: InputDecoration(labelText: s.t('campaigns_tab')),
                  items: [
                    DropdownMenuItem(
                      value: CampaignType.familyNeed,
                      child: Text('🏠 ${s.t('campaign_type_family')}'),
                    ),
                    DropdownMenuItem(
                      value: CampaignType.restaurantMeals,
                      child: Text('🍽️ ${s.t('campaign_type_meals')}'),
                    ),
                    DropdownMenuItem(
                      value: CampaignType.project,
                      child: Text('📦 ${s.t('campaign_type_project')}'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => type = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s.t('target_amount'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unitCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('unit_label'),
                    hintText: 'وجبة / سلة / ربطة خبز',
                  ),
                ),
                if (type == CampaignType.restaurantMeals) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: restId,
                    decoration: InputDecoration(labelText: s.t('role_donor')),
                    items: widget.controller.restaurants
                        .map((r) => DropdownMenuItem<String?>(
                              value: r.id,
                              child: Text(r.name),
                            ))
                        .toList(),
                    onChanged: (v) => setLocal(() => restId = v),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isUrgent,
                  activeThumbColor: ZadColors.danger,
                  onChanged: (v) => setLocal(() => isUrgent = v),
                  title: Text('🔴 ${s.t('campaign_urgent')}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('skip')),
            ),
            ElevatedButton(
              onPressed: () async {
                final target = double.tryParse(targetCtrl.text.trim()) ?? 0;
                if (titleCtrl.text.trim().isEmpty || target <= 0) return;
                final nextNum = 106 + widget.controller.campaigns.length;
                final rest = restId == null
                    ? null
                    : widget.controller.restaurants
                        .where((r) => r.id == restId)
                        .firstOrNull;
                final cmp = CharityCampaign(
                  id: const Uuid().v4(),
                  caseCode: '#$nextNum',
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  type: type,
                  targetAmount: target,
                  currency: unitCtrl.text.trim().isEmpty
                      ? 'وجبة'
                      : unitCtrl.text.trim(),
                  isUrgent: isUrgent,
                  restaurantId:
                      type == CampaignType.restaurantMeals ? rest?.id : null,
                  restaurantName:
                      type == CampaignType.restaurantMeals ? rest?.name : null,
                  mealCount: type == CampaignType.restaurantMeals
                      ? target.round()
                      : 0,
                  createdAt: DateTime.now(),
                );
                await widget.controller.createCampaign(cmp);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(s.t('publish_now')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProofDialog(CharityCampaign c, AppStrings s) async {
    final noteCtrl = TextEditingController(text: c.proofNote ?? '');
    String? imgPath = c.proofImagePath;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('${s.t('upload_proof')} (${c.caseCode})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: InputDecoration(hintText: s.t('proof_note_hint')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await _picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1000,
                    imageQuality: 70,
                  );
                  if (f != null) setLocal(() => imgPath = f.path);
                },
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(
                    imgPath == null ? s.t('upload_proof') : 'Photo Ready ✓'),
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
                if (noteCtrl.text.trim().isEmpty) return;
                await widget.controller.uploadCampaignProof(
                  campaignId: c.id,
                  proofImagePath: imgPath,
                  proofNote: noteCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(s.t('save_changes')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final pendingContribs = widget.controller.allCampaignContributions
        .where((cc) => cc.status == IbanDonationStatus.pending)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ElevatedButton.icon(
          onPressed: () => _showCreateCampaignDialog(s),
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: Text(s.t('create_campaign')),
        ),
        if (pendingContribs.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            '⏳ ${s.t('pending_transfers_note')} (${pendingContribs.length})',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: ZadColors.accent,
            ),
          ),
          const SizedBox(height: 8),
          ...pendingContribs.map((cc) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: ZadColors.accentLight,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${cc.campaignCaseCode} • ${cc.amount.toStringAsFixed(0)} ${cc.currency} (${cc.referenceCode})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: s.t('copy_ref'),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: cc.referenceCode));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.t('ref_copied'))),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '👤 ${cc.donorName} (${cc.isAnonymous ? "مخفي للعامة" : "ظاهر"}) • ${cc.campaignTitle}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      if (cc.senderName.isNotEmpty)
                        Text('🏦 المحوّل: ${cc.senderName}',
                            style: const TextStyle(fontSize: 12.5)),
                      if (cc.note.isNotEmpty)
                        Text('📝 ${cc.note}',
                            style: const TextStyle(fontSize: 12.5)),
                      Text('📅 ${fmt.format(cc.createdAt)}',
                          style: const TextStyle(
                              fontSize: 11.5, color: ZadColors.textSecondary)),
                      if (cc.receiptImagePath != null &&
                          File(cc.receiptImagePath!).existsSync()) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(cc.receiptImagePath!),
                            height: 110,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => widget.controller
                                  .confirmCampaignContribution(cc.id),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(s.t('confirm_amount')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(80, 48),
                              foregroundColor: ZadColors.danger,
                              side: const BorderSide(color: ZadColors.danger),
                            ),
                            onPressed: () => widget.controller
                                .rejectCampaignContribution(cc.id),
                            child: Text(s.t('reject')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )),
        ],
        const SizedBox(height: 18),
        Text(
          '${s.t('campaigns_tab')} (${widget.controller.campaigns.length})',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        ...widget.controller.campaigns.map(
          (c) => Card(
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
                          '${c.caseCode} • ${c.title}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: c.isCompleted
                            ? ZadColors.primaryLight
                            : ZadColors.accentLight,
                        label: Text('${c.progressPercent}%'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: c.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: c.isCompleted ? ZadColors.success : ZadColors.primary,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${c.raisedAmount.toStringAsFixed(0)} / ${c.targetAmount.toStringAsFixed(0)} ${c.currency}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showProofDialog(c, s),
                    icon: const Icon(Icons.verified_outlined, size: 18),
                    label: Text(s.t('upload_proof')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
