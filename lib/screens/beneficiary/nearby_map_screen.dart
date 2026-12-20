import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import 'listing_detail_screen.dart';

class NearbyMapScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onClaimSuccess;
  const NearbyMapScreen({
    super.key,
    required this.controller,
    required this.onClaimSuccess,
  });

  @override
  State<NearbyMapScreen> createState() => _NearbyMapScreenState();
}

class _NearbyMapScreenState extends State<NearbyMapScreen> {
  FoodListing? _selected;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final active =
        widget.controller.listings.where((l) => l.isClaimable).toList();
    final center = LatLng(widget.controller.userLat, widget.controller.userLng);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('nav_map'))),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: active.isNotEmpty
                  ? LatLng(active.first.lat, active.first.lng)
                  : center,
              initialZoom: 13.5,
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.zad.app',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: center,
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: ZadColors.info,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                    ),
                  ),
                  ...active.map(
                    (l) => Marker(
                      point: LatLng(l.lat, l.lng),
                      width: 66,
                      height: 50,
                      child: GestureDetector(
                        onTap: () => setState(() => _selected = l),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _selected?.id == l.id
                                    ? ZadColors.accent
                                    : ZadColors.primary,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.restaurant_rounded,
                                      size: 13, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${l.remainingQty}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 20,
                              color: _selected?.id == l.id
                                  ? ZadColors.accent
                                  : ZadColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_selected != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _selected!.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: ZadColors.primaryLight,
                            label: Text(
                              formatListingRemaining(_selected!, s),
                              style: const TextStyle(
                                color: ZadColors.primaryDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_selected!.restaurantName} • ${formatCountdown(_selected!.expiresAt, s)}',
                        style: const TextStyle(
                          color: ZadColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () async {
                          final item = _selected!;
                          final claimed = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ListingDetailScreen(
                                controller: widget.controller,
                                listing: item,
                              ),
                            ),
                          );
                          if (claimed == true) widget.onClaimSuccess();
                        },
                        child: Text(s.t('claim_now')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
