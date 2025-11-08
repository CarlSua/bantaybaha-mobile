import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:overlay_support/overlay_support.dart';

// Background message handler is now handled by FCMService

/// Handles Firebase Cloud Messaging registration and foreground display.
class NotificationService {
  NotificationService._internal();
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;

  Future<void> initializeNotifications() async {
    // iOS/macOS permission request; on Android 13+ POST_NOTIFICATIONS is handled by manifest permission
    final NotificationSettings settings = await _messaging.requestPermission();
    debugPrint('[FCM] Permission status: ${settings.authorizationStatus}');

    // Background handler is now registered in main.dart via FCMService

    // Foreground messages
    _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final String title = message.notification?.title ?? 'Notification';
      final String body = message.notification?.body ?? '';
      debugPrint('[FCM][FG] $title - $body | data=${message.data}');

      // Show in-app notification banner
      showSimpleNotification(
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: body.isNotEmpty ? Text(body) : null,
        background: Colors.blueGrey.shade900,
        foreground: Colors.white,
        slideDismissDirection: DismissDirection.horizontal,
      );
    });

    // When a user taps a notification to open the app
    _onMessageOpenedAppSub?.cancel();
    _onMessageOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      debugPrint('[FCM][OPEN] data=${message.data}');
    });

    // If app was launched by tapping a notification (terminated state)
    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('[FCM][INITIAL] data=${initialMessage.data}');
      // Handle deep-link/navigation here if necessary
    }
  }

  Future<String?> getDeviceToken() async {
    final String? token = await _messaging.getToken();
    debugPrint('[FCM] Device token: $token');
    return token;
  }

  void dispose() {
    _onMessageSub?.cancel();
    _onMessageOpenedAppSub?.cancel();
  }
}
