/// Data model representing a flood report/notification.
class FloodReportModel {
  final String id;
  final String sensorId;
  final String level;
  final String location;
  final double value;
  final String type;
  final String message;
  final String title;
  final String createdAt;
  final int createdAtMs;

  const FloodReportModel({
    required this.id,
    required this.sensorId,
    required this.level,
    required this.location,
    required this.value,
    required this.type,
    required this.message,
    required this.title,
    required this.createdAt,
    required this.createdAtMs,
  });

  /// Create from Firestore document.
  factory FloodReportModel.fromFirestore(Map<String, dynamic> data, String id) {
    return FloodReportModel(
      id: id,
      sensorId: data['sensorId'] ?? 'Unknown',
      level: data['level'] ?? 'unknown',
      location: data['location'] ?? 'Unknown Location',
      value: (data['value'] as num?)?.toDouble() ?? 0.0,
      type: data['type'] ?? 'unknown',
      message: data['message'] ?? '',
      title: data['title'] ?? '',
      createdAt: data['createdAt'] ?? 'Unknown Date',
      createdAtMs: data['createdAtMs'] ?? 0,
    );
  }

  /// Convert to map for UI consumption.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sensorId': sensorId,
      'level': level,
      'location': location,
      'value': value,
      'type': type,
      'message': message,
      'title': title,
      'createdAt': createdAt,
      'createdAtMs': createdAtMs,
    };
  }
}

