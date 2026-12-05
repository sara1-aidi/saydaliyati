import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// One place found by a search.
class Place {
  const Place(this.label, this.point);
  final String label;
  final LatLng point;
}

/// Address <-> coordinates using OpenStreetMap's free Nominatim service.
///
/// No API key is needed, but its usage policy asks for at most 1 request per
/// second and an identifying User-Agent, so the map screen waits for the map
/// to stop moving before asking for an address.
class Geocoding {
  static const _host = 'nominatim.openstreetmap.org';

  static Map<String, String> get _headers => {
        'Accept': 'application/json',
        // Browsers refuse to let a page set User-Agent; they send their own.
        if (!kIsWeb) 'User-Agent': 'Saydaliyati/1.0 (student project)',
      };

  /// Readable address of a point, or null if nothing was found / no network.
  static Future<String?> reverse(LatLng point) async {
    final uri = Uri.https(_host, '/reverse', {
      'format': 'jsonv2',
      'lat': '${point.latitude}',
      'lon': '${point.longitude}',
      'zoom': '18',
      'addressdetails': '0',
    });
    try {
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return data is Map ? data['display_name'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  /// Places matching what the user typed (max 5).
  static Future<List<Place>> search(String query) async {
    final uri = Uri.https(_host, '/search', {
      'format': 'jsonv2',
      'q': query,
      'limit': '5',
    });
    try {
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is! List) return const [];
      return [
        for (final item in data.whereType<Map>())
          Place(
            item['display_name'] as String,
            LatLng(
                double.parse('${item['lat']}'), double.parse('${item['lon']}')),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }
}
