import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class ResolvedLocation {
  final double lat;
  final double lng;
  final String district;
  final String fullAddress;

  const ResolvedLocation({
    required this.lat,
    required this.lng,
    required this.district,
    required this.fullAddress,
  });
}

/// 100% Free GPS + Reverse Geocoding via OpenStreetMap Nominatim (No API Key / $0)
class LocationService {
  static Future<ResolvedLocation> detectCurrentLocationAndAddress({
    String lang = 'ar',
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('LOCATION_DISABLED');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw Exception('LOCATION_PERMISSION_DENIED');
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return reverseGeocode(pos.latitude, pos.longitude, lang: lang);
  }

  static Future<ResolvedLocation> reverseGeocode(
    double lat,
    double lng, {
    String lang = 'ar',
  }) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&accept-language=$lang',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'ZadCharityApp/1.1 (contact@zad.app)'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};
        final district = (addr['suburb'] ??
                addr['neighbourhood'] ??
                addr['city_district'] ??
                addr['town'] ??
                addr['city'] ??
                addr['state'] ??
                '')
            .toString();

        final parts = <String>[
          if (addr['road'] != null) addr['road'].toString(),
          if (addr['house_number'] != null) addr['house_number'].toString(),
          if (district.isNotEmpty) district,
          if (addr['city'] != null && addr['city'].toString() != district)
            addr['city'].toString(),
        ];

        final fullAddress = parts.isNotEmpty
            ? parts.join('، ')
            : (data['display_name'] ?? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}')
                .toString();

        return ResolvedLocation(
          lat: lat,
          lng: lng,
          district: district.isNotEmpty
              ? district
              : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
          fullAddress: fullAddress,
        );
      }
    } catch (_) {
      // Fallback to coordinates if offline
    }
    return ResolvedLocation(
      lat: lat,
      lng: lng,
      district: '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
      fullAddress: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
    );
  }
}
