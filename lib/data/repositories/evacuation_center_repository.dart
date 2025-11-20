import '../../core/utils/location_utils.dart';
import '../datasources/realtime_database_datasource.dart';
import '../models/evacuation_center_model.dart';

/// Repository for evacuation center-related operations.
class EvacuationCenterRepository {
  /// Get evacuation centers stream from Realtime Database.
  Stream<List<EvacuationCenterModel>> getEvacuationCentersStream() {
    return RealtimeDatabaseDataSource.getEvacuationCentersStream();
  }

  /// Fetch evacuation centers once.
  Future<List<EvacuationCenterModel>> fetchEvacuationCentersOnce() async {
    return RealtimeDatabaseDataSource.fetchEvacuationCentersOnce();
  }

  /// Find the nearest evacuation center to user's location.
  Future<EvacuationCenterModel?> findNearestEvacuationCenter(
    double originLat,
    double originLng,
  ) async {
    final centers = await fetchEvacuationCentersOnce();
    if (centers.isEmpty) return null;

    EvacuationCenterModel? nearest;
    double? bestDistance;

    for (final center in centers) {
      final distance = LocationUtils.calculateDistance(
        originLat,
        originLng,
        center.latitude,
        center.longitude,
      );

      if (bestDistance == null || distance < bestDistance) {
        bestDistance = distance;
        nearest = center;
      }
    }

    return nearest;
  }

  /// Get nearby evacuation centers within a radius.
  List<EvacuationCenterModel> getNearbyEvacuationCenters(
    List<EvacuationCenterModel> centers,
    double sensorLat,
    double sensorLng,
    double radiusKm,
  ) {
    final List<EvacuationCenterModel> result = [];
    for (final center in centers) {
      final dist = LocationUtils.calculateDistance(
        sensorLat,
        sensorLng,
        center.latitude,
        center.longitude,
      );
      if (dist <= radiusKm) {
        result.add(center);
      }
    }
    // Sort by distance (would need to add distance property to model)
    return result;
  }
}

