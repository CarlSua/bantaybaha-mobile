import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../constants.dart';

/// Provides read-only accessors for flood-related notifications in Firestore.
class FirebaseReportsService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _notificationsCollection = 'notifications';

  /// Fetch all notifications from the notifications collection
  static Future<List<Map<String, dynamic>>> getFloodReports() async {
    try {
      final QuerySnapshot snapshot = await _firestore
          .collection(_notificationsCollection)
          .orderBy('createdAtMs', descending: true)
          .get();

      final List<Map<String, dynamic>> reports = [];

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null) {
          reports.add({
            'id': doc.id,
            'sensorId': data['sensorId'] ?? 'Unknown',
            'level': data['level'] ?? 'unknown',
            'location': data['location'] ?? 'Unknown Location',
            'value': (data['value'] as num?)?.toDouble() ?? 0.0,
            'type': data['type'] ?? 'unknown',
            'message': data['message'] ?? '',
            'title': data['title'] ?? '',
            'createdAt': data['createdAt'] ?? 'Unknown Date',
            'createdAtMs': data['createdAtMs'] ?? 0,
          });
        }
      }

      if (kDebugMode) {
        print('Fetched ${reports.length} notifications');
      }

      return reports;
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching notifications: $e');
      }
      return [];
    }
  }

  /// Get real-time notifications stream
  static Stream<List<Map<String, dynamic>>> getFloodReportsStream() {
    return _firestore
        .collection(_notificationsCollection)
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .map((snapshot) {
          final List<Map<String, dynamic>> reports = [];

          for (final doc in snapshot.docs) {
            final data = doc.data() as Map<String, dynamic>?;
            if (data != null) {
              reports.add({
                'id': doc.id,
                'sensorId': data['sensorId'] ?? 'Unknown',
                'level': data['level'] ?? 'unknown',
                'location': data['location'] ?? 'Unknown Location',
                'value': (data['value'] as num?)?.toDouble() ?? 0.0,
                'type': data['type'] ?? 'unknown',
                'message': data['message'] ?? '',
                'title': data['title'] ?? '',
                'createdAt': data['createdAt'] ?? 'Unknown Date',
                'createdAtMs': data['createdAtMs'] ?? 0,
              });
            }
          }

          return reports;
        })
        .handleError((e, __) {
          if (kDebugMode) {
            print('Flood reports stream error: $e');
          }
        });
  }

  /// Get flood reports by severity level
  static Future<List<Map<String, dynamic>>> getFloodReportsByLevel(
    String level,
  ) async {
    try {
      final QuerySnapshot snapshot = await _firestore
          .collection(_notificationsCollection)
          .where('type', isEqualTo: 'waterlevel')
          .where('level', isEqualTo: level)
          .orderBy('createdAtMs', descending: true)
          .get();

      final List<Map<String, dynamic>> reports = [];

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null) {
          reports.add({
            'id': doc.id,
            'sensorId': data['sensorId'] ?? 'Unknown',
            'level': data['level'] ?? 'unknown',
            'location': data['location'] ?? 'Unknown Location',
            'value': (data['value'] as num?)?.toDouble() ?? 0.0,
            'type': data['type'] ?? 'waterlevel',
            'createdAt': data['createdAt'] ?? 'Unknown Date',
            'createdAtMs': data['createdAtMs'] ?? 0,
          });
        }
      }

      return reports;
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching flood reports by level: $e');
      }
      return [];
    }
  }

  /// Get recent flood reports (last 24 hours)
  static Future<List<Map<String, dynamic>>> getRecentFloodReports() async {
    try {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(hours: 24));
      final yesterdayMs = yesterday.millisecondsSinceEpoch;

      final QuerySnapshot snapshot = await _firestore
          .collection(_notificationsCollection)
          .where('type', isEqualTo: 'waterlevel')
          .where('createdAtMs', isGreaterThan: yesterdayMs)
          .orderBy('createdAtMs', descending: true)
          .get();

      final List<Map<String, dynamic>> reports = [];

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null) {
          reports.add({
            'id': doc.id,
            'sensorId': data['sensorId'] ?? 'Unknown',
            'level': data['level'] ?? 'unknown',
            'location': data['location'] ?? 'Unknown Location',
            'value': (data['value'] as num?)?.toDouble() ?? 0.0,
            'type': data['type'] ?? 'waterlevel',
            'createdAt': data['createdAt'] ?? 'Unknown Date',
            'createdAtMs': data['createdAtMs'] ?? 0,
          });
        }
      }

      return reports;
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching recent flood reports: $e');
      }
      return [];
    }
  }

  /// Get critical flood reports only
  static Future<List<Map<String, dynamic>>> getCriticalFloodReports() async {
    return getFloodReportsByLevel(FloodLevel.critical);
  }

  /// Get high severity flood reports
  static Future<List<Map<String, dynamic>>> getHighFloodReports() async {
    return getFloodReportsByLevel(FloodLevel.high);
  }

  /// Get flood report statistics
  static Future<Map<String, int>> getFloodReportStats() async {
    try {
      final allReports = await getFloodReports();

      final Map<String, int> stats = {
        'total': allReports.length,
        'critical': 0,
        'high': 0,
        'medium': 0,
        'low': 0,
        'safe': 0,
      };

      for (final report in allReports) {
        final level = report['level'] as String;
        if (stats.containsKey(level)) {
          stats[level] = (stats[level] ?? 0) + 1;
        }
      }

      return stats;
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching flood report stats: $e');
      }
      return {
        'total': 0,
        FloodLevel.critical: 0,
        FloodLevel.high: 0,
        FloodLevel.medium: 0,
        FloodLevel.low: 0,
        FloodLevel.safe: 0,
      };
    }
  }
}
