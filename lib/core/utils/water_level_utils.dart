/// Utility functions for water level calculations and classifications.
class WaterLevelUtils {
  WaterLevelUtils._();

  // Thresholds in meters
  static const double critical = 100;
  static const double high = 80;
  static const double medium = 60;
  static const double low = 30;
  static const double safe = 0;

  /// Returns a lowercase level identifier matching `FloodLevel` constants:
  /// 'critical' | 'high' | 'medium' | 'low' | 'safe'
  static String levelFor(double waterLevelMeters) {
    if (waterLevelMeters >= critical) return 'critical';
    if (waterLevelMeters >= high) return 'high';
    if (waterLevelMeters >= medium) return 'medium';
    if (waterLevelMeters >= low) return 'low';
    return 'safe';
  }

  /// Minimum threshold at which to trigger alerts (MEDIUM and above).
  static double get minAlertThreshold => medium;

  /// Whether this water level should trigger an alert (MEDIUM+).
  static bool shouldTriggerAlert(double waterLevelMeters) {
    return waterLevelMeters >= minAlertThreshold;
  }
}

