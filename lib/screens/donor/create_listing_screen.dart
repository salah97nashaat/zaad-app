import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';

class CreateListingScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onPublished;
  const CreateListingScreen({
    super.key,
    required this.controller,
    required this.onPublished,
  });

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _allergensCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '10');
  final _maxPerClaimCtrl = TextEditingController(text: '5');
  final _picker = ImagePicker();

  String _category = 'cooked';
  String _unit = 'portion'; // portion | kg | liter | tray | whole_batch
  ListingType _type = ListingType.free;
  int _quantity = 10;
  int _hoursValid = 3;
  bool _limitPerClaim = false;
  bool _freshConfirmed = true;
  final List<String> _imagePaths = [];
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _allergensCtrl.dispose();
    _qtyCtrl.dispose();
    _maxPerClaimCtrl.dispose();
    super.dispose();
  }

  void _setQty(int val) {
    final safe = val.clamp(1, 500);
    setState(() {
      _quantity = safe;
      _qtyCtrl.text = '$safe';
    });
  }

  void _applyTemplate(
    String title,
    String desc,
    String category,
    String allergens,
    String unit,
    int qty,
  ) {
    setState(() {
      _titleCtrl.text = title;
      _descCtrl.text = desc;
      _category = category;
      _allergensCtrl.text = allergens;
      _unit = unit;
      _quantity = qty;
      _qtyCtrl.text = '$qty';
    });
  }

  void _repostLast() {
    final rest = widget.controller.donorRestaurant;
    if (rest == null) return;
    final mine = widget.controller.listings
        .where((l) => l.restaurantId == rest.id)
        .toList();
    if (mine.isEmpty) return;
    final last = mine.first;
    setState(() {
      _titleCtrl.text = last.title;
      _descCtrl.text = last.description;
      _category = last.category;
      _allergensCtrl.text = last.allergens;
      _unit = last.unit;
      _quantity = last.quantity;
      _qtyCtrl.text = '${last.quantity}';
      _type = last.type;
      _limitPerClaim = last.maxPerClaim != null;
      if (last.maxPerClaim != null) {
        _maxPerClaimCtrl.text = '${last.maxPerClaim}';
      }
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_imagePaths.length >= 3) return;
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 900,
        imageQuality: 65,
      );
      if (file != null) {
        setState(() => _imagePaths.add(file.path));
      }
    } catch (_) {}
  }

  Future<void> _publish() async {
    final rest = widget.controller.donorRestaurant;
    if (rest == null || _titleCtrl.text.trim().isEmpty || !_freshConfirmed) {
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final end = now.add(Duration(hours: _hoursValid));
      final finalQty = _unit == 'whole_batch'
          ? 1
          : (int.tryParse(_qtyCtrl.text.trim()) ?? _quantity).clamp(1, 500);
      final maxCap = (_limitPerClaim && _unit != 'whole_batch')
          ? (int.tryParse(_maxPerClaimCtrl.text.trim()) ?? 5).clamp(1, finalQty)
          : null;

      final listing = FoodListing(
        id: const Uuid().v4(),
        restaurantId: rest.id,
        restaurantName: rest.name,
        restaurantAddress: rest.address,
        restaurantDistrict: rest.district,
        lat: rest.lat,
        lng: rest.lng,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        category: _category,
        allergens: _allergensCtrl.text.trim(),
        imagePaths: List.from(_imagePaths),
        quantity: finalQty,
        remainingQty: finalQty,
        unit: _unit,
        maxPerClaim: maxCap,
        type: _type,
        pickupStart: now,
        pickupEnd: end,
        expiresAt: end,
        status: ListingStatus.available,
        safetyConfirmed: _freshConfirmed,
        createdAt: now,
      );
      await widget.controller.publishListing(listing);
      _titleCtrl.clear();
      _descCtrl.clear();
      _allergensCtrl.clear();
      _imagePaths.clear();
      widget.onPublished();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final rest = widget.controller.donorRestaurant;
    final canPublish = rest != null && rest.isActive;
    final isWholeBatch = _unit == 'whole_batch';

    final units = [
      ('whole_batch', s.t('unit_whole_batch')),
      ('portion', s.t('unit_portion')),
      ('kg', s.t('unit_kg')),
      ('liter', s.t('unit_liter')),
      ('tray', s.t('unit_tray')),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(s.t('nav_publish'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!canPublish)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ZadColors.accentLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(s.t('donor_pending_banner')),
            ),
          OutlinedButton.icon(
            onPressed: _repostLast,
            icon: const Icon(Icons.replay_rounded),
            label: Text(s.t('quick_repost')),
          ),
          const SizedBox(height: 14),
          Text(
            s.t('templates_title'),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: const Text('🍗 وجبة طعام'),
                onPressed: () => _applyTemplate(
                  'وجبة طعام',
                  'وجبة طعام جاهزة',
                  'cooked',
                  '',
                  'portion',
                  10,
                ),
              ),
              ActionChip(
                label: const Text('🍚 رز'),
                onPressed: () => _applyTemplate(
                  'رز',
                  'كمية رز',
                  'cooked',
                  '',
                  'kg',
                  5,
                ),
              ),
              ActionChip(
                label: const Text('🍲 شوربة'),
                onPressed: () => _applyTemplate(
                  'شوربة',
                  'كمية شوربة',
                  'cooked',
                  '',
                  'whole_batch',
                  1,
                ),
              ),
              ActionChip(
                label: const Text('🥐 مخبوزات'),
                onPressed: () => _applyTemplate(
                  'مخبوزات',
                  'خبز ومعجنات',
                  'bakery',
                  '',
                  'portion',
                  20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          if (_imagePaths.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _imagePaths.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_imagePaths[i]),
                        width: 84,
                        height: 84,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () => setState(() => _imagePaths.removeAt(i)),
                        child: const CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.black54,
                          child:
                              Icon(Icons.close, size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _titleCtrl,
            decoration: InputDecoration(labelText: s.t('listing_title')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: InputDecoration(labelText: s.t('listing_desc')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _allergensCtrl,
            decoration: InputDecoration(labelText: s.t('allergens')),
          ),
          const SizedBox(height: 14),
          Text(
            s.t('unit_label'),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: units.map((u) {
              final (key, label) = u;
              final selected = _unit == key;
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                selectedColor: ZadColors.primary,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : ZadColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => setState(() => _unit = key),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          if (isWholeBatch)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ZadColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.soup_kitchen_rounded,
                      color: ZadColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.t('whole_batch_hint'),
                      style: const TextStyle(
                        color: ZadColors.primaryDark,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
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
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _quantity > 1
                                  ? () => _setQty(_quantity - 1)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            SizedBox(
                              width: 68,
                              child: TextField(
                                controller: _qtyCtrl,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 8),
                                ),
                                onChanged: (v) {
                                  final parsed = int.tryParse(v);
                                  if (parsed != null && parsed > 0) {
                                    setState(() => _quantity = parsed);
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              onPressed: () => _setQty(_quantity + 1),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [3, 5, 10, 20, 30]
                          .map((n) => ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text('$n'),
                                onPressed: () => _setQty(n),
                              ))
                          .toList(),
                    ),
                    const Divider(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _limitPerClaim,
                      activeThumbColor: ZadColors.primary,
                      onChanged: (v) => setState(() => _limitPerClaim = v),
                      title: Text(
                        s.t('max_per_claim_toggle'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      subtitle: Text(
                        s.t('max_per_claim_open'),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    if (_limitPerClaim)
                      TextField(
                        controller: _maxPerClaimCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.t('max_per_claim_hint'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          SegmentedButton<ListingType>(
            segments: [
              ButtonSegment(
                value: ListingType.free,
                label: Text(s.t('free_badge')),
              ),
              ButtonSegment(
                value: ListingType.suspended,
                label: Text(s.t('suspended_badge')),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (set) => setState(() => _type = set.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(s.t('hours_valid'),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _hoursValid > 1
                            ? () => setState(() => _hoursValid--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('${_hoursValid}h',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      IconButton(
                        onPressed: _hoursValid < 12
                            ? () => setState(() => _hoursValid++)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          CheckboxListTile(
            value: _freshConfirmed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: ZadColors.primary,
            onChanged: (v) => setState(() => _freshConfirmed = v ?? false),
            title: Text(
              s.t('fresh_pledge'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: (_saving || !canPublish || !_freshConfirmed)
                ? null
                : _publish,
            icon: const Icon(Icons.publish_rounded),
            label: Text(_saving ? '...' : s.t('publish_now')),
          ),
        ],
      ),
    );
  }
}
