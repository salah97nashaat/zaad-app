import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';

class IbanDonationScreen extends StatefulWidget {
  final AppController controller;
  final bool embedded;
  const IbanDonationScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  @override
  State<IbanDonationScreen> createState() => _IbanDonationScreenState();
}

class _IbanDonationScreenState extends State<IbanDonationScreen> {
  final _qtyCtrl = TextEditingController(text: '5');
  final _senderCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _picker = ImagePicker();

  late String _refCode;
  int _selectedPackage = 0;
  int _qty = 5;
  String? _selectedRestaurantId;
  String? _receiptPath;
  bool _submitting = false;

  static const _packages = [
    (
      title: 'وجبات طعام',
      unit: 'portion',
      price: 100.0,
      icon: '🍗',
    ),
    (
      title: 'سلال مخبوزات',
      unit: 'portion',
      price: 50.0,
      icon: '🥐',
    ),
    (
      title: 'صينية رز (بالكيلو)',
      unit: 'kg',
      price: 120.0,
      icon: '🍚',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _refCode = 'ZAD-DON-${1000 + Random().nextInt(9000)}';
    _senderCtrl.text = widget.controller.currentUser?.name ?? '';
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _senderCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setQty(int v) {
    final safe = v.clamp(1, 500);
    setState(() {
      _qty = safe;
      _qtyCtrl.text = '$safe';
    });
  }

  Future<void> _pickReceipt() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 70,
      );
      if (file != null) setState(() => _receiptPath = file.path);
    } catch (_) {}
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    final user = widget.controller.currentUser;
    if (widget.controller.isGuest || user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('guest_must_register')),
          action: SnackBarAction(
            label: s.t('register'),
            onPressed: widget.controller.exitGuestMode,
          ),
        ),
      );
      return;
    }
    final pkg = _packages[_selectedPackage];
    final cfg = widget.controller.ibanConfig;

    final chosenRest = _selectedRestaurantId == null
        ? null
        : widget.controller.restaurants
            .where((r) => r.id == _selectedRestaurantId)
            .firstOrNull;

    setState(() => _submitting = true);
    try {
      final donation = IbanDonation(
        id: const Uuid().v4(),
        referenceCode: _refCode,
        donorUserId: user.id,
        donorName: user.name,
        donorRole: user.role,
        restaurantId: chosenRest?.id,
        restaurantName: chosenRest?.name ?? s.t('general_zad_fund'),
        itemTitle: pkg.title,
        unit: pkg.unit,
        quantity: _qty,
        unitPrice: pkg.price,
        totalAmount: pkg.price * _qty,
        currency: cfg.currency,
        senderName: _senderCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
        receiptImagePath: _receiptPath,
        status: IbanDonationStatus.pending,
        createdAt: DateTime.now(),
      );
      await widget.controller.submitIbanDonation(donation);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('iban_submitted_ok')),
          backgroundColor: ZadColors.success,
        ),
      );
      setState(() {
        _refCode = 'ZAD-DON-${1000 + Random().nextInt(9000)}';
        _receiptPath = null;
        _noteCtrl.clear();
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cfg = widget.controller.ibanConfig;
    final pkg = _packages[_selectedPackage];
    final total = pkg.price * _qty;
    final activeRestaurants =
        widget.controller.restaurants.where((r) => r.isActive).toList();
    final fmt = DateFormat('dd/MM HH:mm');

    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [ZadColors.primary, ZadColors.primaryDark],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.volunteer_activism_rounded,
                        color: ZadColors.accent, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('donate_iban_title'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  s.t('donate_iban_sub'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Text(
            s.t('donation_package'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          const SizedBox(height: 8),
          ...List.generate(_packages.length, (i) {
            final p = _packages[i];
            final selected = _selectedPackage == i;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: selected ? ZadColors.primaryLight : ZadColors.surface,
              child: ListTile(
                leading: Text(p.icon, style: const TextStyle(fontSize: 26)),
                title: Text(
                  p.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${p.price.toStringAsFixed(0)} ${cfg.currency} / ${formatUnitName(p.unit, s)}',
                ),
                trailing: Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? ZadColors.primary : ZadColors.border,
                ),
                onTap: () => setState(() => _selectedPackage = i),
              ),
            );
          }),

          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.t('quantity'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Row(
                        children: [
                          IconButton(
                            onPressed:
                                _qty > 1 ? () => _setQty(_qty - 1) : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          SizedBox(
                            width: 64,
                            child: TextField(
                              controller: _qtyCtrl,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 6),
                              ),
                              onChanged: (v) {
                                final p = int.tryParse(v);
                                if (p != null && p > 0) {
                                  setState(() => _qty = p.clamp(1, 500));
                                }
                              },
                            ),
                          ),
                          IconButton(
                            onPressed: () => _setQty(_qty + 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [1, 5, 10, 20, 50]
                        .map((n) => ActionChip(
                              visualDensity: VisualDensity.compact,
                              label: Text('$n'),
                              onPressed: () => _setQty(n),
                            ))
                        .toList(),
                  ),
                  const Divider(height: 22),
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedRestaurantId,
                    decoration: InputDecoration(
                      labelText: s.t('choose_restaurant_optional'),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(s.t('general_zad_fund')),
                      ),
                      ...activeRestaurants.map(
                        (r) => DropdownMenuItem<String?>(
                          value: r.id,
                          child: Text('${r.name} (${r.district})'),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedRestaurantId = v),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ZadColors.accentLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.t('total_to_transfer'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${total.toStringAsFixed(0)} ${cfg.currency}',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: ZadColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_balance_rounded,
                          color: ZadColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        cfg.bankName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cfg.accountHolder,
                    style: const TextStyle(color: ZadColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ZadColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ZadColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            cfg.iban,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: cfg.iban));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.t('iban_copied'))),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: Text(s.t('copy_iban')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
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
                                  fontWeight: FontWeight.w800,
                                  color: ZadColors.primaryDark,
                                  fontSize: 14,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _refCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.t('ref_copied'))),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: Text(s.t('copy_ref')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _senderCtrl,
                    decoration: InputDecoration(
                      labelText: s.t('sender_name_hint'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: s.t('optional_notes'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _pickReceipt,
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(
                      _receiptPath == null
                          ? s.t('upload_receipt')
                          : '${s.t('upload_receipt')} ✓',
                    ),
                  ),
                  if (_receiptPath != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_receiptPath!),
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      _submitting ? '...' : s.t('submit_iban_donation'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (widget.controller.myIbanDonations.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              s.t('my_iban_donations'),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            ...widget.controller.myIbanDonations.map((d) {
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
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    '${d.itemTitle} (${formatClaimQty(d.quantity, d.unit, s)})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${d.referenceCode} • ${d.totalAmount.toStringAsFixed(0)} ${d.currency} • ${fmt.format(d.createdAt)}',
                    style: const TextStyle(fontSize: 12),
                  ),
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
                ),
              );
            }),
          ],
        ],
      );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('donate_iban_title'))),
      body: body,
    );
  }
}
