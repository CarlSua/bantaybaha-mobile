/// Centralized application constants and shared types.
///
/// Keep only values that are reused across multiple files. Avoid placing
/// feature-specific values here.
class AppConstants {
  AppConstants._();

  // App
  static const String appTitle = 'BantayBaha';

  // Routes
  static const String routeHome = '/home';
  static const String routeDebugNotifications = '/debug/notifications';

  // Colors
  static const int primaryColorHex = 0xFF1976D2; // Material blue 700

  // Auth
  /// OTP resend cooldown in seconds.
  static const int otpResendCooldownSeconds = 60;

  // Location
  static const double defaultLatitude = 11.0519; // Bogo City
  static const double defaultLongitude = 124.0043;

  // Weather API
  static const String weatherApiKey = '7046252d1a0e5abf363e005e7c706aff';
}

/// Lightweight enum-like class to represent flood levels used in UI and data.
class FloodLevel {
  FloodLevel._();

  static const String critical = 'critical';
  static const String high = 'high';
  static const String medium = 'medium';
  static const String low = 'low';
  static const String safe = 'safe';
}

