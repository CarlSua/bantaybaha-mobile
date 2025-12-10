/// Utility functions for water pressure calculations and classifications.
class WaterPressureUtils {
  WaterPressureUtils._();

  // Thresholds in kilopascals (kPa)
  static const double critical = 300;
  static const double high = 200;
  static const double medium = 100;
  static const double low = 70;

  /// Returns a lowercase level identifier:
  /// 'extreme' | 'high' | 'medium' | 'low' | 'safe'
  static String levelFor(double pressureKpa) {
    if (pressureKpa >= critical) return 'critical';
    if (pressureKpa >= high) return 'high';
    if (pressureKpa >= medium) return 'medium';
    if (pressureKpa >= low) return 'low';
    return 'low';
  }

  /// Minimum threshold at which to trigger alerts (MEDIUM and above).
  static double get minAlertThreshold => medium;

  /// Whether this water pressure should trigger an alert (MEDIUM+).
  static bool shouldTriggerAlert(double pressureKpa) {
    return pressureKpa >= minAlertThreshold;
  }
}
