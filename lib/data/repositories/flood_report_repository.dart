import '../../core/constants/app_constants.dart';
import '../datasources/firestore_datasource.dart';
import '../models/flood_report_model.dart';

/// Repository for flood report-related operations.
class FloodReportRepository {
  /// Get flood reports stream from Firestore.
  Stream<List<FloodReportModel>> getFloodReportsStream() {
    return FirestoreDataSource.getFloodReportsStream();
  }

  /// Fetch all flood reports once.
  Future<List<FloodReportModel>> getFloodReports() async {
    return FirestoreDataSource.getFloodReports();
  }

  /// Get flood reports by severity level.
  Future<List<FloodReportModel>> getFloodReportsByLevel(String level) async {
    final allReports = await getFloodReports();
    return allReports.where((report) => report.level == level).toList();
  }

  /// Get recent flood reports (last 24 hours).
  Future<List<FloodReportModel>> getRecentFloodReports() async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(hours: 24));
    final yesterdayMs = yesterday.millisecondsSinceEpoch;

    final allReports = await getFloodReports();
    return allReports
        .where((report) => report.createdAtMs > yesterdayMs)
        .toList();
  }

  /// Get critical flood reports only.
  Future<List<FloodReportModel>> getCriticalFloodReports() async {
    return getFloodReportsByLevel(FloodLevel.critical);
  }

  /// Get high severity flood reports.
  Future<List<FloodReportModel>> getHighFloodReports() async {
    return getFloodReportsByLevel(FloodLevel.high);
  }

  /// Get flood report statistics.
  Future<Map<String, int>> getFloodReportStats() async {
    final allReports = await getFloodReports();

    final Map<String, int> stats = {
      'total': allReports.length,
      FloodLevel.critical: 0,
      FloodLevel.high: 0,
      FloodLevel.medium: 0,
      FloodLevel.low: 0,
      FloodLevel.safe: 0,
    };

    for (final report in allReports) {
      final level = report.level;
      if (stats.containsKey(level)) {
        stats[level] = (stats[level] ?? 0) + 1;
      }
    }

    return stats;
  }
}

