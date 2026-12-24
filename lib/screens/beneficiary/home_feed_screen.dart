import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/zad_models.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import 'listing_detail_screen.dart';
import 'nearby_map_screen.dart';

class HomeFeedScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onClaimSuccess;
  const HomeFeedScreen({
    super.key,
    required this.controller,
    required this.onClaimSuccess,
  });

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  String _search = '';
  String _filter = 'all';

  List<FoodListing> _filteredListings() {
    final active =
        widget.controller.listings.where((l) => l.isClaimable).toList();
    final q = _search.trim().toLowerCase();

    var list = active.where((l) {
      if (q.isNotEmpty) {
        final match = l.title.toLowerCase().contains(q) ||
            l.restaurantName.toLowerCase().contains(q) ||
            l.restaurantDistrict.toLowerCase().contains(q);
        if (!match) return false;
      }
      if (_filter == 'free') return l.type == ListingType.free;
      if (_filter == 'suspended') return l.type == ListingType.suspended;
      return true;
    }).toList();

    if (_filter == 'nearest' && widget.controller.hasUserLocation) {
      list.sort((a, b) => widget.controller
          .distanceKm(a.lat, a.lng)
          .compareTo(widget.controller.distanceKm(b.lat, b.lng)));
    }
    return list;
  }

  Future<void> _activateLocation(AppStrings s) async {
    final ok = await widget.controller.enableUserLocation();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? s.t('location_enabled_ok') : s.t('location_denied_msg'),
        ),
        backgroundColor: ok ? ZadColors.success : ZadColors.accent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final user = widget.controller.currentUser;
    final items = _filteredListings();

    final filters = [
      ('all', s.t('filter_all')),
      ('nearest', s.t('filter_nearest')),
      ('free', s.t('filter_free')),
      ('suspended', s.t('filter_suspended')),
    ];

    final langButton = PopupMenuButton<String>(
      onSelected: widget.controller.setLanguage,
      tooltip: s.t('language'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: ZadColors.primaryLight,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded,
                size: 16, color: ZadColors.primary),
            const SizedBox(width: 4),
            Text(
              widget.controller.languageCode.toUpperCase(),
              style: const TextStyle(
                color: ZadColors.primaryDark,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'ar', child: Text('العربية (AR)')),
        PopupMenuItem(value: 'tr', child: Text('Türkçe (TR)')),
        PopupMenuItem(value: 'en', child: Text('English (EN)')),
      ],
    );

    final mapAndQuota = <Widget>[
      if (user != null) NotificationsBellButton(controller: widget.controller),
      IconButton(
        tooltip: s.t('my_location_tooltip'),
        icon: widget.controller.locatingUser
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                widget.controller.hasUserLocation
                    ? Icons.my_location_rounded
                    : Icons.location_searching_rounded,
                color: widget.controller.hasUserLocation
                    ? ZadColors.success
                    : ZadColors.primary,
              ),
        onPressed: () => _activateLocation(s),
      ),
      IconButton(
        tooltip: s.t('nav_map'),
        icon: const Icon(Icons.map_outlined, color: ZadColors.primary),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => NearbyMapScreen(
              controller: widget.controller,
              onClaimSuccess: widget.onClaimSuccess,
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: ZadColors.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${widget.controller.weeklyRemainingQuota}/${user?.weeklyQuota ?? 7}',
              style: const TextStyle(
                color: ZadColors.primaryDark,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        // Top-right physically: leading in RTL (Arabic), trailing in LTR (TR/EN)
        leadingWidth: s.isRtl ? 86 : null,
        leading: s.isRtl ? Center(child: langButton) : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/zaad_logo.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            Text(s.t('app_name')),
          ],
        ),
        actions: s.isRtl ? mapAndQuota : [...mapAndQuota, langButton],
      ),
      body: RefreshIndicator(
        onRefresh: widget.controller.refreshAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: s.t('search_hint'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final (key, label) = filters[i];
                  final selected = _filter == key;
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    selectedColor: ZadColors.primary,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : ZadColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) async {
                      setState(() => _filter = key);
                      if (key == 'nearest' &&
                          !widget.controller.hasUserLocation) {
                        await _activateLocation(s);
                      }
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 64),
                child: Column(
                  children: [
                    const Icon(Icons.no_meals_rounded,
                        size: 56, color: ZadColors.textSecondary),
                    const SizedBox(height: 12),
                    Text(
                      s.t('no_listings'),
                      style: const TextStyle(color: ZadColors.textSecondary),
                    ),
                  ],
                ),
              )
            else
              ...items.map((item) => _ListingCard(
                    listing: item,
                    distanceKm: widget.controller.hasUserLocation
                        ? widget.controller.distanceKm(item.lat, item.lng)
                        : null,
                    onTap: () async {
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
                  )),
          ],
        ),
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  final FoodListing listing;
  final double? distanceKm;
  final VoidCallback onTap;

  const _ListingCard({
    required this.listing,
    required this.distanceKm,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isSuspended = listing.type == ListingType.suspended;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                FoodVisualBanner(listing: listing, height: 142),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isSuspended ? ZadColors.accent : ZadColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isSuspended
                          ? s.t('suspended_badge')
                          : s.t('free_badge'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined,
                            color: ZadColors.accent, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${s.t('ends_in')} ${formatCountdown(listing.expiresAt, s)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          listing.title,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: ZadColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          formatListingRemaining(listing, s),
                          style: const TextStyle(
                            color: ZadColors.primaryDark,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.storefront_rounded,
                          size: 16, color: ZadColors.primary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${listing.restaurantName} • ${listing.restaurantDistrict}',
                          style: const TextStyle(
                            color: ZadColors.textSecondary,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (distanceKm != null) ...[
                        const Icon(Icons.near_me_outlined,
                            size: 15, color: ZadColors.textSecondary),
                        const SizedBox(width: 2),
                        Text(
                          '${distanceKm!.toStringAsFixed(1)} ${s.t('km_away')}',
                          style: const TextStyle(
                            color: ZadColors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
