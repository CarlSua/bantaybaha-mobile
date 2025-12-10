import '../../core/utils/location_utils.dart';
import '../datasources/realtime_database_datasource.dart';
import '../models/sensor_model.dart';

/// Repository for sensor-related operations.
class SensorRepository {
  /// Get sensors stream from Realtime Database.
  Stream<List<SensorModel>> getSensorsStream() {
    return RealtimeDatabaseDataSource.getSensorsStream();
  }

  /// Find the nearest sensor to user's location.
  SensorModel? findNearestSensor(
    List<SensorModel> sensors,
    double userLat,
    double userLng,
  ) {
    if (sensors.isEmpty) return null;

    SensorModel? nearestSensor;
    double? nearestDistance;

    for (final sensor in sensors) {
      final distance = LocationUtils.calculateDistance(
        userLat,
        userLng,
        sensor.latitude,
        sensor.longitude,
      );

      if (nearestDistance == null || distance < nearestDistance) {
        nearestDistance = distance;
        nearestSensor = sensor;
      }
    }

    return nearestSensor;
  }
}

