import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../firebase_options.dart';
import '../models/evacuation_center_model.dart';
import '../models/sensor_model.dart';

/// Data source for Firebase Realtime Database operations.
class RealtimeDatabaseDataSource {
  static FirebaseDatabase? _instance;

  /// Initialize the Realtime Database instance.
  static Future<void> init() async {
    if (_instance != null) return;
    final String? url = DefaultFirebaseOptions.currentPlatform.databaseURL;
    _instance = url != null
        ? FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url)
        : FirebaseDatabase.instance;
    _instance!.setLoggingEnabled(true);
  }

  /// Get the configured database instance.
  static FirebaseDatabase get db {
    return _instance ?? FirebaseDatabase.instance;
  }

  /// Get a reference under the configured instance.
  static DatabaseReference ref(String path) => db.ref(path);

  /// Get sensors stream from Realtime Database.
  static Stream<List<SensorModel>> getSensorsStream() {
    final ref = RealtimeDatabaseDataSource.ref('sensors');
    ref.keepSynced(true);
    return ref.onValue.map((event) {
      final List<SensorModel> sensors = [];
      for (final child in event.snapshot.children) {
        final data = child.value as Map?;
        if (data == null) continue;
        final sensorId = child.key ?? 'unknown';
        try {
          sensors.add(SensorModel.fromFirebase(
            Map<String, dynamic>.from(data),
            sensorId,
          ));
        } catch (_) {
          // Skip malformed data
        }
      }
      return sensors;
    });
  }

  /// Get evacuation centers stream from Realtime Database.
  static Stream<List<EvacuationCenterModel>> getEvacuationCentersStream() {
    final ref = RealtimeDatabaseDataSource.ref('evacuationCenter');
    ref.keepSynced(true);
    return ref.onValue.map((event) {
      final List<EvacuationCenterModel> centers = [];
      for (final child in event.snapshot.children) {
        final data = child.value as Map?;
        if (data == null) continue;
        final centerId = child.key ?? 'unknown';
        try {
          centers.add(EvacuationCenterModel.fromFirebase(
            Map<String, dynamic>.from(data),
            centerId,
          ));
        } catch (_) {
          // Skip malformed data
        }
      }
      return centers;
    });
  }

  /// Fetch evacuation centers once.
  static Future<List<EvacuationCenterModel>> fetchEvacuationCentersOnce() async {
    final ref = RealtimeDatabaseDataSource.ref('evacuationCenter');
    final snapshot = await ref.get();
    final List<EvacuationCenterModel> centers = [];
    for (final child in snapshot.children) {
      final data = child.value as Map?;
      if (data == null) continue;
      final centerId = child.key ?? 'unknown';
      try {
        centers.add(EvacuationCenterModel.fromFirebase(
          Map<String, dynamic>.from(data),
          centerId,
        ));
      } catch (_) {
        // Skip malformed data
      }
    }
    return centers;
  }
}

