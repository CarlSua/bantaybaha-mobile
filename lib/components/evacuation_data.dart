import 'package:firebase_database/firebase_database.dart';
import '../core/utils/location_utils.dart';
import '../data/datasources/realtime_database_datasource.dart';

final List<Map<String, dynamic>> evacuationCenters = [];

void initializeEvacuationCentersListener() {
  final DatabaseReference ref = RealtimeDatabaseDataSource.ref('evacuationCenter');

  // ignore: no_leading_underscores_for_local_identifiers
  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  ref.onValue.listen(
    (DatabaseEvent event) {
      try {
        final List<Map<String, dynamic>> centers = [];
        for (final DataSnapshot child in event.snapshot.children) {
          final data = child.value as Map?;
          if (data == null) continue;
          final String location = (data['location'] ?? 'Unknown Location')
              .toString();
          final double lat = _toDouble(data['lat']) ?? 0.0;
          final double lng = _toDouble(data['long']) ?? 0.0;
          final String? imageUrl = (data['imageUrl'] ?? data['ImageUrl'])
              ?.toString();

          centers.add({
            'id': child.key,
            'name': location, // For UI titles
            'address': location, // For UI subtitle fields expecting 'address'
            'lat': lat,
            'lng': lng,
            'imageUrl': imageUrl,
          });
        }
        evacuationCenters
          ..clear()
          ..addAll(centers);
      } catch (_) {
        // Silently ignore malformed data
      }
    },
    onError: (_) {
      // No-op on error
    },
  );
}

/// Fetch evacuation centers once from RTDB and return as a list of maps
/// with keys: 'id','name','address','lat','lng','imageUrl'.
Future<List<Map<String, dynamic>>> fetchEvacuationCentersOnce() async {
  final DatabaseReference ref = RealtimeDatabaseDataSource.ref('evacuationCenter');

  // ignore: no_leading_underscores_for_local_identifiers
  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  final DataSnapshot snap = await ref.get();
  final List<Map<String, dynamic>> centers = [];
  for (final child in snap.children) {
    final data = child.value as Map?;
    if (data == null) continue;
    final String location = (data['location'] ?? 'Unknown Location').toString();
    final double lat = _toDouble(data['lat']) ?? 0.0;
    final double lng = _toDouble(data['long']) ?? 0.0;
    final String? imageUrl = (data['imageUrl'] ?? data['ImageUrl'])?.toString();
    centers.add({
      'id': child.key,
      'name': location,
      'address': location,
      'lat': lat,
      'lng': lng,
      'imageUrl': imageUrl,
    });
  }
  return centers;
}

/// Compute the nearest evacuation center to the given coordinates.
Future<Map<String, dynamic>?> fetchNearestEvacuationCenterFrom(
  double originLat,
  double originLng,
) async {
  // Prefer in-memory list if already populated; otherwise fetch once
  List<Map<String, dynamic>> centers = evacuationCenters.isNotEmpty
      ? List<Map<String, dynamic>>.from(evacuationCenters)
      : await fetchEvacuationCentersOnce();
  if (centers.isEmpty) return null;

  double bestDist = double.infinity;
  Map<String, dynamic>? best;
  for (final c in centers) {
    final d = calculateDistance(
      originLat,
      originLng,
      (c['lat'] as num).toDouble(),
      (c['lng'] as num).toDouble(),
    );
    if (d < bestDist) {
      bestDist = d;
      best = {...c, 'distance': bestDist};
    }
  }
  return best;
}

double calculateDistance(lat1, lon1, lat2, lon2) {
  return LocationUtils.calculateDistance(
    (lat1 as num).toDouble(),
    (lon1 as num).toDouble(),
    (lat2 as num).toDouble(),
    (lon2 as num).toDouble(),
  );
}

// Removed unused buildSensorsWithNearestEvac which had a self-referential bug.

List<Map<String, dynamic>> getNearbyEvacCenters(
  double sensorLat,
  double sensorLng,
  double radiusKm,
) {
  final List<Map<String, dynamic>> result = [];
  for (final center in evacuationCenters) {
    final dist = calculateDistance(
      sensorLat,
      sensorLng,
      center['lat'],
      center['lng'],
    );
    if (dist <= radiusKm) {
      final c = Map<String, dynamic>.from(center);
      c['distance'] = dist;
      result.add(c);
    }
  }
  // Sort by distance
  result.sort(
    (a, b) => (a['distance'] as double).compareTo(b['distance'] as double),
  );
  return result;
}
