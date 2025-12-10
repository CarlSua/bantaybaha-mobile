import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/flood_report_model.dart';

/// Data source for Firestore operations.
class FirestoreDataSource {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _notificationsCollection = 'notifications';
  static const String _usersCollection = 'users';

  /// Get flood reports stream from Firestore.
  static Stream<List<FloodReportModel>> getFloodReportsStream() {
    return _firestore
        .collection(_notificationsCollection)
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .map((snapshot) {
      final List<FloodReportModel> reports = [];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        try {
          reports.add(FloodReportModel.fromFirestore(data, doc.id));
        } catch (_) {
          // Skip malformed data
        }
      }
      return reports;
    });
  }

  /// Fetch all flood reports once.
  static Future<List<FloodReportModel>> getFloodReports() async {
    final snapshot = await _firestore
        .collection(_notificationsCollection)
        .orderBy('createdAtMs', descending: true)
        .get();

    final List<FloodReportModel> reports = [];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      try {
        reports.add(FloodReportModel.fromFirestore(data, doc.id));
      } catch (_) {
        // Skip malformed data
      }
    }
    return reports;
  }

  /// Add alert to Firestore notifications collection.
  static Future<void> addAlert({
    required String level,
    required double waterLevel,
    required String location,
    required String sensorId,
    String type = 'waterlevel',
  }) async {
    final now = DateTime.now();
    await _firestore.collection(_notificationsCollection).add({
      'sensorId': sensorId,
      'level': level,
      'type': type,
      'value': waterLevel,
      'location': location,
      'title': 'Flood Level Alert (${level.toUpperCase()})',
      'message': 'Water level is at $level or higher at $location - ${waterLevel.toStringAsFixed(1)}m',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });
  }

  /// Add rain alert to Firestore.
  static Future<void> addRainAlert({
    required String level,
    required double rainMm,
    required String location,
    required String sensorId,
  }) async {
    final now = DateTime.now();
    await _firestore.collection(_notificationsCollection).add({
      'sensorId': sensorId,
      'level': level,
      'type': 'rain',
      'value': rainMm,
      'location': location,
      'title': 'Rain Alert (${level.toUpperCase()})',
      'message': 'Rain precipitation at $location - ${rainMm.toStringAsFixed(1)} mm',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });
  }

  /// Add water pressure alert to Firestore.
  static Future<void> addWaterPressureAlert({
    required String level,
    required double pressureKpa,
    required String location,
    required String sensorId,
  }) async {
    final now = DateTime.now();
    await _firestore.collection(_notificationsCollection).add({
      'sensorId': sensorId,
      'level': level,
      'type': 'waterpressure',
      'value': pressureKpa,
      'location': location,
      'title': 'Water Pressure Alert (${level.toUpperCase()})',
      'message':
          'Water pressure at $location is ${pressureKpa.toStringAsFixed(1)} kPa ($level)',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });
  }

  /// Save user data to Firestore.
  static Future<void> saveUser({
    required String userId,
    required String phoneNumber,
  }) async {
    final userDocRef = _firestore.collection(_usersCollection).doc(userId);
    final userDoc = await userDocRef.get();

    if (!userDoc.exists) {
      await userDocRef.set({
        'phonenumber': phoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Update user's last login time.
  static Future<void> updateLastLogin(String userId) async {
    await _firestore.collection(_usersCollection).doc(userId).update({
      'lastLoginAt': FieldValue.serverTimestamp(),
    });
  }

  /// Get user data from Firestore.
  static Future<Map<String, dynamic>?> getUserData(String userId) async {
    final doc = await _firestore.collection(_usersCollection).doc(userId).get();
    if (doc.exists) {
      return doc.data();
    }
    return null;
  }
}

