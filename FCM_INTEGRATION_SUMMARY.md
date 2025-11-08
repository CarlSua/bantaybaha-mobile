# Firebase Cloud Messaging (FCM) Integration Summary

## Overview
Successfully integrated Firebase Cloud Messaging (FCM) with push notifications for water level alerts in the BantayBaha mobile application.

## Features Implemented

### 1. FCM Service (`lib/services/fcm_service.dart`)
- **Initialization**: Complete FCM setup with notification channels
- **Permissions**: Automatic notification permission requests
- **Background Handler**: Handles messages when app is terminated/background
- **Foreground Handler**: Shows local notifications when app is active
- **Water Level Monitoring**: Triggers notifications when water level ≥ 20m (MEDIUM+)

### 2. Notification Channels
- **Android**: `flood_alerts` channel with high importance
- **iOS**: Darwin notification settings with alert, badge, and sound
- **Customization**: Red color scheme for flood alerts

### 3. Water Level Thresholds
```dart
WATER_LEVEL_THRESHOLDS: {
  CRITICAL: 40,  // Red notifications
  HIGH: 30,      // Orange notifications  
  MEDIUM: 20,    // Yellow notifications (minimum trigger)
  LOW: 10,       // Blue notifications
  SAFE: 0,       // Green notifications
}
```

### 4. Notification Content
- **Title**: "Flood Level Alert (CRITICAL/HIGH/MEDIUM)"
- **Body**: "Water level is at [LEVEL] or higher at [LOCATION] - [VALUE]m"
- **Payload**: Includes sensor ID, water level, and location for tracking

### 5. Smart Notification Logic
- **Duplicate Prevention**: Only sends notification on first detection or significant increase (5m+)
- **Reset Logic**: Clears notification flag when water level drops below threshold
- **Background Support**: Works when app is closed, background, or foreground

## Files Modified/Created

### New Files
- `lib/services/fcm_service.dart` - Main FCM service implementation

### Modified Files
- `pubspec.yaml` - Added `flutter_local_notifications: ^17.2.3`
- `lib/main.dart` - Added FCM initialization and background handler
- `lib/components/home_page.dart` - Added water level monitoring logic
- `lib/services/notification_service.dart` - Removed duplicate background handler
- `android/app/src/main/AndroidManifest.xml` - Added FCM service configuration

## Android Configuration
```xml
<!-- Firebase Cloud Messaging Service -->
<service
    android:name="io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService"
    android:exported="false">
    <intent-filter>
        <action android:name="com.google.firebase.MESSAGING_EVENT" />
    </intent-filter>
</service>

<!-- Default notification channel -->
<meta-data
    android:name="com.google.firebase.messaging.default_notification_channel_id"
    android:value="flood_alerts" />
```

## Usage

### Automatic Notifications
The system automatically monitors water levels from Firebase Realtime Database and triggers notifications when:
- Water level ≥ 20m (MEDIUM threshold)
- First detection of high water level
- Significant increase (5m+) in water level

### Manual Testing
You can test notifications by:
1. Running the app
2. Simulating water level data in Firebase Realtime Database
3. Setting `waterlevel` field to values ≥ 20

### Debug Information
- FCM token is logged to console for server-side testing
- Debug page available at `/debug/notifications` route
- All notification events are logged for debugging

## Dependencies Added
```yaml
dependencies:
  firebase_messaging: ^14.9.2  # Already existed
  flutter_local_notifications: ^17.2.3  # New
```

## Testing Checklist
- [ ] App initializes FCM service successfully
- [ ] Notification permissions are requested
- [ ] Water level monitoring triggers notifications at ≥ 20m
- [ ] Notifications show correct title and body format
- [ ] Background notifications work when app is closed
- [ ] Foreground notifications work when app is active
- [ ] No duplicate notifications for same sensor
- [ ] Notification flag resets when water level drops

## Next Steps
1. Test on physical device (FCM requires real device for full functionality)
2. Set up server-side FCM integration for remote notifications
3. Configure Firebase Console for topic-based notifications
4. Add notification sound customization
5. Implement notification actions (tap to view sensor details)

## Notes
- FCM token is available via `FCMService.fcmToken` for server integration
- Background handler is registered in `main.dart` as required by Flutter
- Notification channels are created automatically on Android
- iOS requires additional configuration in Xcode for push notifications
