import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Result of a routing calculation.
class RoutingResult {
  final List<LatLng> points;
  final double distanceKm; // kilometers
  final double durationMin; // minutes
  final List<Map<String, dynamic>>? steps; // optional raw steps

  RoutingResult({
    required this.points,
    required this.distanceKm,
    required this.durationMin,
    this.steps,
  });
}

/// Service for calculating routes using OSRM API.
class RoutingService {
  /// Fetch an accurate route using OSRM public API.
  /// Profiles: 'driving', 'walking', 'cycling'. Defaults to 'driving'.
  static Future<RoutingResult> getRoute({
    required LatLng start,
    required LatLng end,
    String profile = 'driving',
  }) async {
    final String mapped = _mapProfile(profile);
    final String url =
        'https://router.project-osrm.org/route/v1/$mapped/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson&steps=true';

    final http.Response resp = await http.get(Uri.parse(url));
    if (resp.statusCode != 200) {
      throw Exception('Routing API error: ${resp.statusCode}');
    }
    final Map<String, dynamic> jsonBody = json.decode(resp.body);
    if (jsonBody['code'] != 'Ok' ||
        jsonBody['routes'] == null ||
        (jsonBody['routes'] as List).isEmpty) {
      throw Exception('No route found');
    }

    final route = (jsonBody['routes'] as List).first as Map<String, dynamic>;
    final geometry = route['geometry'] as Map<String, dynamic>;
    final coords = (geometry['coordinates'] as List)
        .cast<List>()
        .map<LatLng>(
          (c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
        )
        .toList();
    final distanceMeters = (route['distance'] as num).toDouble();
    final durationSeconds = (route['duration'] as num).toDouble();

    return RoutingResult(
      points: coords,
      distanceKm: distanceMeters / 1000.0,
      durationMin: durationSeconds / 60.0,
      steps: (route['legs'] as List?)?.isNotEmpty == true
          ? List<Map<String, dynamic>>.from(
              ((route['legs'] as List).first as Map<String, dynamic>)['steps']
                  as List,
            )
          : null,
    );
  }

  static String _mapProfile(String profile) {
    switch (profile) {
      case 'driving-car':
      case 'driving-ecar':
      case 'driving':
        return 'driving';
      case 'foot-walking':
      case 'walking':
        return 'walking';
      case 'cycling-regular':
      case 'cycling':
        return 'cycling';
      case 'wheelchair':
        return 'walking';
      default:
        return 'driving';
    }
  }
}

