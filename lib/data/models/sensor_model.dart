/// Data model representing a flood sensor.
class SensorModel {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double waterLevel;
  final double rainPrecipitation;
  final double waterPressure;
  final String status;

  const SensorModel({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.waterLevel,
    required this.rainPrecipitation,
    required this.waterPressure,
    required this.status,
  });

  /// Create from Firebase Realtime Database snapshot.
  factory SensorModel.fromFirebase(Map<String, dynamic> data, String id) {
    double? parseNum(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    final sensorLocation = (data['sensorLocation'] ?? data['sensorlocation'])
            ?.toString() ??
        'Unknown Sensor';
    final statusRaw = data['status']?.toString() ?? '';
    final lat = parseNum(data['sensorlat']) ?? 0.0;
    final lng = parseNum(data['sensorlong']) ?? 0.0;
    final waterLevel = parseNum(data['waterlevel']) ?? 0.0;
    final rainPrec = parseNum(data['rainprecipitation']) ?? 0.0;
    final waterPress = parseNum(data['waterpressure']) ?? 0.0;

    final status = statusRaw.isNotEmpty
        ? statusRaw.toUpperCase()
        : (waterLevel >= 2.0
            ? 'HIGH'
            : (waterLevel >= 1.0 ? 'MEDIUM' : 'LOW'));

    return SensorModel(
      id: id,
      name: sensorLocation,
      latitude: lat,
      longitude: lng,
      waterLevel: waterLevel,
      rainPrecipitation: rainPrec,
      waterPressure: waterPress,
      status: status,
    );
  }

  /// Convert to map for UI consumption.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'lat': latitude,
      'lng': longitude,
      'waterLevel': waterLevel,
      'rainPrecipitation': rainPrecipitation,
      'waterPressure': waterPressure,
      'status': status,
    };
  }
}

