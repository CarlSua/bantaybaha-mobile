/// Utility functions for rain precipitation calculations and classifications.
class RainUtils {
  RainUtils._();

  // Thresholds in mm
  static const double red = 200;
  static const double orange = 100;
  static const double yellow = 70;

  /// Returns 'red' | 'orange' | 'yellow' | 'none'
  static String levelFor(double rainMm) {
    if (rainMm >= red) return 'red';
    if (rainMm >= orange) return 'orange';
    if (rainMm >= yellow) return 'yellow';
    return 'none';
  }

  /// Minimum threshold at which to trigger alerts (YELLOW and above).
  static double get minAlertThreshold => yellow;

  /// Whether this rain level should trigger an alert (YELLOW+).
  static bool shouldTriggerAlert(double rainMm) {
    return rainMm >= minAlertThreshold;
  }
}

