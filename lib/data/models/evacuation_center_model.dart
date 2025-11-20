/// Data model representing an evacuation center.
class EvacuationCenterModel {
  final String id;
  final String name;
  final String location;
  final double latitude;
  final double longitude;
  final String? imageUrl;
  final String? date;

  const EvacuationCenterModel({
    required this.id,
    required this.name,
    required this.location,
    required this.latitude,
    required this.longitude,
    this.imageUrl,
    this.date,
  });

  /// Create from Firebase Realtime Database snapshot.
  factory EvacuationCenterModel.fromFirebase(Map<String, dynamic> data, String id) {
    double? parseNum(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    final location = data['location']?.toString() ?? 'Unknown Location';
    final lat = parseNum(data['lat']) ?? 0.0;
    final lng = parseNum(data['long']) ?? 0.0;
    final imageUrl = data['imageUrl']?.toString();
    final date = data['date']?.toString();

    return EvacuationCenterModel(
      id: id,
      name: location,
      location: location,
      latitude: lat,
      longitude: lng,
      imageUrl: imageUrl,
      date: date,
    );
  }

  /// Convert to map for UI consumption.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'imageUrl': imageUrl,
      'date': date,
    };
  }
}

