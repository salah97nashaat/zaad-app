import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/location_service.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import '../shared/campaigns_hub_screen.dart';
import '../shared/privacy_policy_screen.dart';

class RestaurantProfileScreen extends StatefulWidget {
  final AppController controller;
  const RestaurantProfileScreen({super.key, required this.controller});

  @override
  State<RestaurantProfileScreen> createState() =>
      _RestaurantProfileScreenState();
}

class _RestaurantProfileScreenState extends State<RestaurantProfileScreen> {
  final _mapController = MapController();
  late TextEditingController _nameCtrl;
  late TextEditingController _addrCtrl;
  late TextEditingController _districtCtrl;
  late double _lat;
  late double _lng;
  bool _detecting = false;

  @override
  void initState() {
    super.initState();
    final r = widget.controller.donorRestaurant;
    _nameCtrl = TextEditingController(text: r?.name ?? '');
    _addrCtrl = TextEditingController(text: r?.address ?? '');
    _districtCtrl = TextEditingController(text: r?.district ?? '');
    _lat = r?.lat ?? AppConfig.defaultLat;
    _lng = r?.lng ?? AppConfig.defaultLng;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectGpsAndFill() async {
    final s = AppStrings.of(context);
    setState(() => _detecting = true);
    try {
      final res = await LocationService.detectCurrentLocationAndAddress(
        lang: widget.controller.languageCode,
      );
      if (!mounted) return;
      setState(() {
        _lat = res.lat;
        _lng = res.lng;
        _districtCtrl.text = res.district;
        _addrCtrl.text = res.fullAddress;
      });
      _mapController.move(LatLng(_lat, _lng), 15.5);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('location_detected')),
          backgroundColor: ZadColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, s)),
          backgroundColor: ZadColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  Future<void> _onMapTap(LatLng pos) async {
    setState(() {
      _lat = pos.latitude;
      _lng = pos.longitude;
      _detecting = true;
    });
    final res = await LocationService.reverseGeocode(
      pos.latitude,
      pos.longitude,
      lang: widget.controller.languageCode,
    );
    if (!mounted) return;
    setState(() {
      _districtCtrl.text = res.district;
      _addrCtrl.text = res.fullAddress;
      _detecting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final rest = widget.controller.donorRestaurant;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('nav_restaurant')),
        actions: [
          IconButton(
            onPressed: () => confirmAndLogout(context, widget.controller),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (rest != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Chip(
                backgroundColor: rest.isActive
                    ? ZadColors.primaryLight
                    : ZadColors.accentLight,
                label: Text(
                  rest.isActive
                      ? '✓ ${s.t('verified_partner')}'
                      : s.t('proxy_pending_badge'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Card(
            color: ZadColors.primaryLight,
            child: ListTile(
              leading: const Icon(Icons.volunteer_activism_rounded,
                  color: ZadColors.primary),
              title: Text(
                s.t('campaigns_hub_title'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                s.t('donate_iban_sub'),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CampaignsHubScreen(controller: widget.controller),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(labelText: s.t('restaurant_name')),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ZadColors.primaryDark,
            ),
            onPressed: _detecting ? null : _detectGpsAndFill,
            icon: _detecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.my_location_rounded),
            label: Text(_detecting
                ? s.t('detecting_location')
                : s.t('detect_location')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _districtCtrl,
            decoration: InputDecoration(labelText: s.t('district')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _addrCtrl,
            maxLines: 2,
            decoration: InputDecoration(labelText: s.t('restaurant_address')),
          ),
          const SizedBox(height: 14),
          Text(
            s.t('tap_map_hint'),
            style: const TextStyle(
              color: ZadColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: LatLng(_lat, _lng),
                  initialZoom: 14.5,
                  onTap: (_, pos) => _onMapTap(pos),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.zaad27.app',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(_lat, _lng),
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.location_pin,
                          color: ZadColors.danger,
                          size: 44,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: rest == null
                ? null
                : () async {
                    await widget.controller.saveRestaurant(
                      rest.copyWith(
                        name: _nameCtrl.text.trim(),
                        address: _addrCtrl.text.trim(),
                        district: _districtCtrl.text.trim(),
                        lat: _lat,
                        lng: _lng,
                      ),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.t('save_changes'))),
                    );
                  },
            child: Text(s.t('save_changes')),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.share_rounded,
                      color: ZadColors.primary),
                  title: Text(
                    s.t('share_app_title'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    s.t('share_app_sub'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: ZadColors.primary),
                  onTap: () => openShareAppSheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.chat_rounded,
                      color: Color(0xFF1D9E53)),
                  title: Text(
                    s.t('contact_whatsapp'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '+${widget.controller.ibanConfig.adminWhatsapp.replaceAll(RegExp(r'[^0-9]'), '')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded,
                      size: 18, color: Color(0xFF1D9E53)),
                  onTap: () => openAdminWhatsApp(context, widget.controller),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined,
                      color: ZadColors.primary),
                  title: Text(s.t('privacy_policy')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined,
                      color: ZadColors.danger),
                  title: Text(
                    s.t('delete_account'),
                    style: const TextStyle(
                      color: ZadColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(s.t('delete_account')),
                        content: Text(s.t('delete_account_confirm')),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(s.t('cancel_btn')),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ZadColors.danger,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(s.t('delete_account')),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await widget.controller.deleteMyAccount();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
