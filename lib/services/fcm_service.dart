import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/utils/rain_utils.dart';
import '../core/utils/water_level_utils.dart';
import '../core/utils/water_pressure_utils.dart';

/// Firebase Cloud Messaging service for handling push notifications
class FCMService {
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static String? _fcmToken;

  /// Initialize FCM service with notification channels and handlers
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Avoid native notification setup on web so the app runs in Chrome
      // without unsupported plugin calls.
      if (kIsWeb) {
        if (kDebugMode) {
          print('FCM Service: running on web, skipping local notification setup.');
        }
        _isInitialized = true;
        return;
      }

      // Initialize local notifications
      await _initializeLocalNotifications();

      // Request permission for notifications
      await _requestPermission();

      // Get FCM token
      _fcmToken = await _firebaseMessaging.getToken();
      if (kDebugMode) {
        print('FCM Token: $_fcmToken');
      }

      // Set up message handlers
      _setupMessageHandlers();

      _isInitialized = true;
      if (kDebugMode) {
        print('FCM Service initialized successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error initializing FCM service: $e');
      }
    }
  }

  /// Initialize local notifications plugin
  static Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channels for Android
    await _createNotificationChannels();
  }

  /// Create notification channels for Android
  static Future<void> _createNotificationChannels() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      const AndroidNotificationChannel floodAlertChannel =
          AndroidNotificationChannel(
            'flood_alerts',
            'Flood Alerts',
            description: 'Notifications for flood level alerts',
            importance: Importance.high,
          );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(floodAlertChannel);
    }
  }

  /// Request notification permissions
  static Future<bool> _requestPermission() async {
    final NotificationSettings settings = await _firebaseMessaging
        .requestPermission();

    if (kDebugMode) {
      print('Notification permission status: ${settings.authorizationStatus}');
    }

    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Set up message handlers for different app states
  static void _setupMessageHandlers() {
    // Handle messages when app is in foreground
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle messages when app is opened from background
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    // Handle messages when app is terminated
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleMessageOpenedApp(message);
      }
    });
  }

  /// Handle foreground messages
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (kDebugMode) {
      print('Received foreground message: ${message.messageId}');
    }

    // Show local notification for foreground messages
    await _showLocalNotification(message);
  }

  /// Handle messages when app is opened from background/terminated
  static void _handleMessageOpenedApp(RemoteMessage message) {
    if (kDebugMode) {
      print('App opened from notification: ${message.messageId}');
    }

    // Handle navigation or specific actions based on message data
    // You can add navigation logic here if needed
  }

  /// Handle notification tap
  static void _onNotificationTapped(NotificationResponse response) {
    if (kDebugMode) {
      print('Notification tapped: ${response.payload}');
    }

    // Handle notification tap actions
    // You can add navigation logic here if needed
  }

  /// Show local notification
  static Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'flood_alerts',
          'Flood Alerts',
          channelDescription: 'Notifications for flood level alerts',
          importance: Importance.high,
          priority: Priority.high,
        );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'Flood Alert',
      message.notification?.body ?? 'Water level alert',
      platformChannelSpecifics,
      payload: message.data.toString(),
    );
  }

  /// Send water pressure alert notification based on pressure in kPa
  static Future<void> sendWaterPressureAlert({
    required double pressureKpa,
    required String location,
    required String sensorId,
  }) async {
    if (!WaterPressureUtils.shouldTriggerAlert(pressureKpa)) return;

    final String level = WaterPressureUtils.levelFor(pressureKpa); // 'extreme'|'high'|'medium'|'low'|'safe'
    if (level == 'low' || level == 'safe') return;

    final String title = 'Water Pressure Alert (${level.toUpperCase()})';

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'water_pressure',
          'Water Pressure Alerts',
          channelDescription: 'Notifications for abnormal water pressure',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      'Water pressure at $location is ${pressureKpa.toStringAsFixed(1)} kPa ($level)',
      platformDetails,
      payload: 'water_pressure_alert:$sensorId:$pressureKpa:$location',
    );

    final FirebaseFirestore firestore = FirebaseFirestore.instance;
    final now = DateTime.now();
    await firestore.collection('notifications').add({
      'sensorId': sensorId,
      'level': level,
      'type': 'waterpressure',
      'value': pressureKpa,
      'location': location,
      'title': title,
      'message':
          'Water pressure at $location is ${pressureKpa.toStringAsFixed(1)} kPa ($level)',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });

    if (kDebugMode) {
      print(
        'Water pressure alert sent: $level at $location (${pressureKpa.toStringAsFixed(1)} kPa)',
      );
    }
  }

  /// Add alert to Firestore notifications collection
  static Future<void> addAlertToFirestore({
    required String level,
    required double waterLevel,
    required String location,
    required String sensorId,
  }) async {
    final FirebaseFirestore firestore = FirebaseFirestore.instance;
    final now = DateTime.now();
    await firestore.collection('notifications').add({
      'sensorId': sensorId,
      'level': level,
      'type': 'waterlevel',
      'value': waterLevel,
      'location': location,
      'title': 'Flood Level Alert (${level.toUpperCase()})',
      'message': 'Water level is at $level or higher at $location - ${waterLevel.toStringAsFixed(1)}m',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });
  }

  /// Send flood alert notification based on water level
  static Future<void> sendFloodAlert({
    required double waterLevel,
    required String location,
    required String sensorId,
  }) async {
    if (!WaterLevelUtils.shouldTriggerAlert(waterLevel)) return;

    final String level = WaterLevelUtils.levelFor(waterLevel); // lowercase
    if (level == 'low' || level == 'safe') return;

    final String title = 'Flood Level Alert (${level.toUpperCase()})';

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'flood_alerts',
          'Flood Alerts',
          channelDescription: 'Notifications for flood level alerts',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000, // Unique ID
      title,
      'Water level is at $level or higher at $location - ${waterLevel.toStringAsFixed(1)}m',
      platformChannelSpecifics,
      payload: 'flood_alert:$sensorId:$waterLevel:$location',
    );

    // Add to Firestore (new!)
    await addAlertToFirestore(
      level: level,
      waterLevel: waterLevel,
      location: location,
      sensorId: sensorId,
    );

    if (kDebugMode) {
      print(
        'Flood alert sent: $level at $location (${waterLevel.toStringAsFixed(1)}m)',
      );
    }
  }

  /// Send rain alert notification based on precipitation in mm
  static Future<void> sendRainAlert({
    required double rainMm,
    required String location,
    required String sensorId,
  }) async {
    if (!RainUtils.shouldTriggerAlert(rainMm)) return;

    final String level = RainUtils.levelFor(rainMm); // 'red'|'orange'|'yellow'
    final String title = 'Rain Alert (${level.toUpperCase()})';

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'flood_alerts',
          'Flood Alerts',
          channelDescription: 'Notifications for flood level alerts',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      'Rain precipitation at $location - ${rainMm.toStringAsFixed(1)} mm',
      platformDetails,
      payload: 'rain_alert:$sensorId:$rainMm:$location',
    );

    // Add to Firestore
    final FirebaseFirestore firestore = FirebaseFirestore.instance;
    final now = DateTime.now();
    await firestore.collection('notifications').add({
      'sensorId': sensorId,
      'level': level, // lowercase
      'type': 'rain',
      'value': rainMm,
      'location': location,
      'title': title,
      'message': 'Rain precipitation at $location - ${rainMm.toStringAsFixed(1)} mm',
      'createdAt': now.toIso8601String(),
      'createdAtMs': now.millisecondsSinceEpoch,
    });

    if (kDebugMode) {
      print('Rain alert sent: ${level.toUpperCase()} at $location (${rainMm.toStringAsFixed(1)} mm)');
    }
  }

  /// Get FCM token
  static String? get fcmToken => _fcmToken;

  /// Subscribe to topic
  static Future<void> subscribeToTopic(String topic) async {
    try {
      await _firebaseMessaging.subscribeToTopic(topic);
      if (kDebugMode) {
        print('Subscribed to topic: $topic');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error subscribing to topic $topic: $e');
      }
    }
  }

  /// Unsubscribe from topic
  static Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      if (kDebugMode) {
        print('Unsubscribed from topic: $topic');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error unsubscribing from topic $topic: $e');
      }
    }
  }

  /// Check if service is initialized
  static bool get isInitialized => _isInitialized;
}

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    print('Handling background message: ${message.messageId}');
  }

  // Handle background message processing here
  // Note: You cannot show local notifications from background handler
  // Local notifications should be handled by the server or foreground handlers
}
