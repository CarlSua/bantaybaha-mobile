import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:overlay_support/overlay_support.dart';

import 'components/evacuation_data.dart';
import 'components/home_page.dart';
import 'constants.dart';
import 'firebase_options.dart';
import 'login_page.dart';
import 'services/auth_service.dart';
import 'services/fcm_service.dart';
import 'services/notification_service.dart';
import 'services/realtime_database_service.dart';
import 'services/user_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {
    // Ignore duplicate initialization errors on hot-restart/hot-reloadi
  }

  // Set up background message handler
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // Initialize FCM service
  await FCMService.initialize();

  // Initialize existing notification service
  await NotificationService().initializeNotifications();

  // Initialize Realtime Database with explicit databaseURL and persistence
  await RealtimeDatabaseService.init();
  initializeEvacuationCentersListener();
  runApp(const BantayBahaApp());
}

class BantayBahaApp extends StatelessWidget {
  const BantayBahaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return OverlaySupport.global(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: AppConstants.appTitle,
        home: const AuthWrapper(),
        routes: {
          AppConstants.routeHome: (_) => const HomePage(),
          AppConstants.routeDebugNotifications: (_) =>
              const NotificationDebugPage(),
        },
      ),
    );
  }
}

/// Auth wrapper to handle authentication state.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: AuthService.authStateChanges,
      builder: (context, snapshot) {
        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  Color(AppConstants.primaryColorHex),
                ),
              ),
            ),
          );
        }

        // If user is authenticated, show home page
        if (snapshot.hasData && snapshot.data != null) {
          // Update last login time when user opens the app
          UserService.updateLastLogin();
          return const HomePage();
        }

        // In development mode, always show login page (no persistent auth)
        // In production, this will show login page when user is not authenticated
        return const LoginPage();
      },
    );
  }
}

/// Simple screen to demo fetching FCM token and in-app notification.
class NotificationDebugPage extends StatefulWidget {
  const NotificationDebugPage({super.key});

  @override
  State<NotificationDebugPage> createState() => _NotificationDebugPageState();
}

class _NotificationDebugPageState extends State<NotificationDebugPage> {
  String? _token;
  bool _loading = false;

  Future<void> _fetchToken() async {
    setState(() => _loading = true);
    final token = await NotificationService().getDeviceToken();
    setState(() {
      _token = token;
      _loading = false;
    });
    if (token != null && context.mounted) {
      ScaffoldMessenger.of(
        // ignore: use_build_context_synchronously
        context,
      ).showSnackBar(const SnackBar(content: Text('Token copied to console')));
    }
  }

  void _showInAppDemo() {
    showSimpleNotification(
      const Text('In-App Notification Demo'),
      subtitle: const Text('This shows when the app is in foreground'),
      background: Colors.teal.shade700,
      foreground: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification Debug')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton(
              onPressed: _loading ? null : _fetchToken,
              child: Text(_loading ? 'Fetching token...' : 'Get FCM Token'),
            ),
            const SizedBox(height: 12),
            SelectableText(
              _token == null ? 'Token: (none yet)' : 'Token: $_token',
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _showInAppDemo,
              child: const Text('Show In-App Notification Demo'),
            ),
          ],
        ),
      ),
    );
  }
}
