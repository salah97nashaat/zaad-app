import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';

class CampaignDetailScreen extends StatefulWidget {
  final AppController controller;
  final String campaignId;
  const CampaignDetailScreen({
    super.key,
    required this.controller,
    required this.campaignId,
  });

  @override
  State<CampaignDetailScreen> createState() => _CampaignDetailScreenState();
}

class _CampaignDetailScreenState extends State<CampaignDetailScreen> {
  final _amountCtrl = TextEditingController(text: '2');
  final _noteCtrl = TextEditingController();

  double _amount = 2;
  bool _isAnonymous = false; // User chooses: show real name OR hide as "فاعل خير"
  late String _refCode;
  bool _submitting = false;

  CharityCampaign? get _campaign => widget.controller.campaigns
      .where((c) => c.id == widget.campaignId)
      .firstOrNull;

  @override
  void initState() {
    super.initState();
    final codeNum = _campaign?.caseCode.replaceAll('#', '') ?? '100';
    _refCode = 'ZAAD-CMP$codeNum-${1000 + Random().nextInt(9000)}';
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setAmount(double val) {
    final safe = val.clamp(1, 10000).toDouble();
    setState(() {
      _amount = safe;
      _amountCtrl.text = safe.toStringAsFixed(0);
    });
  }

  Future<void> _coordinateOnWhatsApp(CharityCampaign c, double qty) async {
    final adminWa = widget.controller.ibanConfig.adminWhatsapp
        .replaceAll(RegExp(r'[^0-9]'), '');
    final user = widget.controller.currentUser;
    final text =
        '🌿 تنسيق مساهمة عينية في تطبيق Zaad\n'
        'الحالة: ${c.caseCode} — ${c.title}\n'
        'المساهمة: ${qty.toStringAsFixed(0)} ${c.currency}\n'
        'المرجع: $_refCode\n'
        'الاسم: ${user?.name ?? ''} (${user?.phone ?? ''})';
    await Clipboard.setData(ClipboardData(text: text));
    final uri = Uri.parse(
      'https://wa.me/$adminWa?text=${Uri.encodeComponent(text)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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

  Future<void> _submit(CharityCampaign c) async {
    final s = AppStrings.of(context);
    final user = widget.controller.currentUser;
    if (widget.controller.isGuest || user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('guest_must_register')),
          action: SnackBarAction(
            label: s.t('register'),
            onPressed: () {
              Navigator.pop(context);
              widget.controller.exitGuestMode();
            },
          ),
        ),
      );
      return;
    }
    final parsed = double.tryParse(_amountCtrl.text.trim()) ?? _amount;
    if (parsed <= 0) return;

    setState(() => _submitting = true);
    try {
      final contrib = CampaignContribution(
        id: const Uuid().v4(),
        campaignId: c.id,
        campaignTitle: c.title,
        campaignCaseCode: c.caseCode,
        referenceCode: _refCode,
        donorUserId: user.id,
        donorName: user.name,
        donorRole: user.role,
        isAnonymous: _isAnonymous,
        amount: parsed,
        currency: c.currency,
        senderName: user.phone,
        note: _noteCtrl.text.trim(),
        status: IbanDonationStatus.pending,
        createdAt: DateTime.now(),
      );
      await widget.controller.submitCampaignContribution(contrib);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('pledge_submitted_ok')),
          backgroundColor: ZadColors.success,
        ),
      );
      await _coordinateOnWhatsApp(c, parsed);
      final codeNum = c.caseCode.replaceAll('#', '');
      setState(() {
        _refCode = 'ZAAD-CMP$codeNum-${1000 + Random().nextInt(9000)}';
        _noteCtrl.clear();
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final fmt = DateFormat('dd/MM/yyyy HH:mm');

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = _campaign;
        if (c == null) {
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final contributors = widget.controller.confirmedContributorsFor(c.id);
        final pendingCount = widget.controller.pendingTransfersCountFor(c.id);

        return Scaffold(
          appBar: AppBar(
            title: Text('${c.caseCode} • ${s.t('campaigns_tab')}'),
            actions: [
              IconButton(
                onPressed: () => _shareOnWhatsApp(c, s),
                icon: const Icon(Icons.share_rounded),
                tooltip: s.t('share_whatsapp'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Progress Summary Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: ZadColors.primaryLight,
                            label: Text(
                              c.caseCode,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                          ),
                          if (c.isUrgent && !c.isCompleted)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: ZadColors.dangerLight,
                              label: Text(
                                '🔴 ${s.t('campaign_urgent')}',
                                style: const TextStyle(
                                  color: ZadColors.danger,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          if (c.isCompleted)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: ZadColors.primaryLight,
                              label: Text(
                                s.t('campaign_completed'),
                                style: const TextStyle(
                                  color: ZadColors.success,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        c.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        c.description,
                        style: const TextStyle(
                          color: ZadColors.textSecondary,
                          height: 1.55,
                        ),
                      ),
                      if (c.restaurantName != null &&
                          c.restaurantName!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.storefront_rounded,
                                size: 18, color: ZadColors.primary),
                            const SizedBox(width: 6),
                            Text(
                              '${c.restaurantName}${c.mealCount > 0 ? ' • ${c.mealCount} ${s.t('unit_portion')}' : ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: ZadColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${s.t('campaign_raised')} ${c.raisedAmount.toStringAsFixed(0)} ${s.t('campaign_of')} ${c.targetAmount.toStringAsFixed(0)} ${c.currency}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: ZadColors.primaryDark,
                            ),
                          ),
                          Text(
                            '${c.progressPercent}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: ZadColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: LinearProgressIndicator(
                          value: c.progress,
                          minHeight: 14,
                          backgroundColor: ZadColors.background,
                          color: c.isCompleted
                              ? ZadColors.success
                              : ZadColors.primary,
                        ),
                      ),
                      if (pendingCount > 0 && !c.isCompleted) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: ZadColors.accentLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.hourglass_top_rounded,
                                  size: 15, color: ZadColors.accent),
                              const SizedBox(width: 6),
                              Text(
                                '${s.t('pending_transfers_note')} ($pendingCount)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ZadColors.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '💚 ${contributors.length} ${s.t('contributors_count')}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (!c.isCompleted)
                            Text(
                              '${s.t('campaign_remaining')}: ${c.remainingAmount.toStringAsFixed(0)} ${c.currency}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ZadColors.accent,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _shareOnWhatsApp(c, s),
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: Text(s.t('share_whatsapp')),
                      ),
                    ],
                  ),
                ),
              ),

              // Proof of Completion Card (if completed & proof uploaded)
              if (c.proofNote?.isNotEmpty == true ||
                  c.proofImagePath != null) ...[
                const SizedBox(height: 14),
                Card(
                  color: ZadColors.primaryLight,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded,
                                color: ZadColors.success),
                            const SizedBox(width: 8),
                            Text(
                              s.t('proof_of_completion'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: ZadColors.primaryDark,
                                fontSize: 15.5,
                              ),
                            ),
                          ],
                        ),
                        if (c.proofNote?.isNotEmpty == true) ...[
                          const SizedBox(height: 8),
                          Text(
                            c.proofNote!,
                            style: const TextStyle(height: 1.5),
                          ),
                        ],
                        if (c.proofImagePath != null &&
                            File(c.proofImagePath!).existsSync()) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(
                              File(c.proofImagePath!),
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              // Contribute via IBAN Box (only while active)
              if (!c.isCompleted) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.t('donate_amount_label'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ...[1.0, 2.0, 5.0, 10.0]
                                .where((v) => v <= c.remainingAmount)
                                .map(
                                  (v) => ChoiceChip(
                                    label: Text(
                                        '${v.toStringAsFixed(0)} ${c.currency}'),
                                    selected: _amount == v,
                                    selectedColor: ZadColors.primary,
                                    labelStyle: TextStyle(
                                      color: _amount == v
                                          ? Colors.white
                                          : ZadColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    onSelected: (_) => _setAmount(v),
                                  ),
                                ),
                            ActionChip(
                              backgroundColor: ZadColors.accentLight,
                              side: const BorderSide(color: ZadColors.accent),
                              label: Text(
                                '⚡ ${s.t('complete_remaining_btn')} (${c.remainingAmount.toStringAsFixed(0)} ${c.currency})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: ZadColors.primaryDark,
                                ),
                              ),
                              onPressed: () => _setAmount(c.remainingAmount),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText:
                                '${s.t('donate_amount_label')} (${c.currency})',
                            prefixIcon:
                                const Icon(Icons.inventory_2_outlined),
                          ),
                          onChanged: (v) {
                            final p = double.tryParse(v);
                            if (p != null && p > 0) {
                              setState(() => _amount = p);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: ZadColors.primary,
                          value: _isAnonymous,
                          onChanged: (v) => setState(() => _isAnonymous = v),
                          title: Text(
                            s.t('hide_my_name'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          subtitle: Text(
                            s.t('show_my_name_desc'),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: ZadColors.primaryLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ZadColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.t('transfer_ref'),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: ZadColors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SelectableText(
                                      _refCode,
                                      style: const TextStyle(
                                        color: ZadColors.primaryDark,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                      ClipboardData(text: _refCode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(s.t('ref_copied'))),
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: Text(s.t('copy_ref')),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _noteCtrl,
                          decoration: InputDecoration(
                            labelText: s.t('optional_notes'),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: _submitting ? null : () => _submit(c),
                          icon: const Icon(Icons.volunteer_activism_rounded),
                          label: Text(
                            _submitting
                                ? '...'
                                : '${s.t('pledge_submit_btn')} (${_amount.toStringAsFixed(0)} ${c.currency})',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // Contributors History List under each Campaign!
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.history_rounded, color: ZadColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    '${s.t('contributors_history')} (${contributors.length})',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (contributors.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        s.t('no_contributors_yet'),
                        style: const TextStyle(color: ZadColors.textSecondary),
                      ),
                    ),
                  ),
                )
              else
                ...contributors.map((cc) {
                  final displayName = cc.isAnonymous
                      ? '${s.t('anonymous_donor_label')} 💚'
                      : cc.donorName;
                  final roleBadge = cc.isAnonymous
                      ? null
                      : switch (cc.donorRole) {
                          UserRole.donor => s.t('role_donor'),
                          UserRole.proxy => s.t('role_proxy'),
                          _ => null,
                        };

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cc.isAnonymous
                            ? ZadColors.primaryLight
                            : ZadColors.accentLight,
                        child: Icon(
                          cc.isAnonymous
                              ? Icons.visibility_off_outlined
                              : (cc.donorRole == UserRole.donor
                                  ? Icons.storefront_rounded
                                  : Icons.favorite_rounded),
                          color: cc.isAnonymous
                              ? ZadColors.primary
                              : ZadColors.accent,
                          size: 20,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              displayName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (roleBadge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: ZadColors.primaryLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                roleBadge,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: ZadColors.primaryDark,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (cc.note.isNotEmpty)
                            Text(
                              cc.note,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          Text(
                            fmt.format(cc.confirmedAt ?? cc.createdAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: ZadColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: ZadColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${cc.amount.toStringAsFixed(0)} ${cc.currency}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: ZadColors.primaryDark,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
