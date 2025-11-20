import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:overlay_support/overlay_support.dart';

/// Handles Firebase Cloud Messaging registration and foreground display.
class NotificationService {
  NotificationService._internal();
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;

  /// Initialize notifications service.
  Future<void> initializeNotifications() async {
    final NotificationSettings settings = await _messaging.requestPermission();
    debugPrint('[FCM] Permission status: ${settings.authorizationStatus}');

    _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final String title = message.notification?.title ?? 'Notification';
      final String body = message.notification?.body ?? '';
      debugPrint('[FCM][FG] $title - $body | data=${message.data}');

      showSimpleNotification(
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: body.isNotEmpty ? Text(body) : null,
        background: Colors.blueGrey.shade900,
        foreground: Colors.white,
        slideDismissDirection: DismissDirection.horizontal,
      );
    });

    _onMessageOpenedAppSub?.cancel();
    _onMessageOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      debugPrint('[FCM][OPEN] data=${message.data}');
    });

    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('[FCM][INITIAL] data=${initialMessage.data}');
    }
  }

  /// Get device FCM token.
  Future<String?> getDeviceToken() async {
    final String? token = await _messaging.getToken();
    debugPrint('[FCM] Device token: $token');
    return token;
  }

  /// Dispose resources.
  void dispose() {
    _onMessageSub?.cancel();
    _onMessageOpenedAppSub?.cancel();
  }
}

