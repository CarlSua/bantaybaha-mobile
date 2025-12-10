import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:overlay_support/overlay_support.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'components/home_page.dart' show HomePage;
import 'core/constants/app_constants.dart';
import 'core/services/auth_service.dart';
import 'core/services/fcm_service.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/realtime_database_datasource.dart';
import 'data/repositories/user_repository.dart';
import 'firebase_options.dart';
import 'login_page.dart' show LoginPage;
import 'onboarding.dart' show OnboardingScreen;
import 'presentation/screens/debug/notification_debug_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {
    // Ignore duplicate initialization errors on hot-restart/hot-reload
  }

  // App Check configuration differs between web and mobile.
  // For now, only activate App Check on non-web platforms so the app can run in Chrome.
  if (!kIsWeb) {
    await FirebaseAppCheck.instance.activate();
  }

  // Background FCM handlers are not supported on web in the same way.
  // Only register the background handler on non-web targets.
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  // Initialize FCM service
  await FCMService.initialize();

  // Initialize notification service
  await NotificationService().initializeNotifications();

  // Initialize Realtime Database
  await RealtimeDatabaseDataSource.init();

  // Note: Evacuation centers listener is now handled by EvacuationCenterRepository
  // The old initializeEvacuationCentersListener() is deprecated but kept for compatibility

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
        theme: AppTheme.lightTheme,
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
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // If user is authenticated, show home page
        if (snapshot.hasData && snapshot.data != null) {
          // Update last login time when user opens the app
          UserRepository().updateLastLogin();
          return const HomePage();
        }

        // If not authenticated, check if onboarding was seen
        return FutureBuilder<bool>(
          future: _hasSeenOnboarding(),
          builder: (context, seenSnapshot) {
            if (seenSnapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final hasSeen = seenSnapshot.data ?? false;
            if (hasSeen) {
              return const LoginPage();
            }
            return const OnboardingScreen();
          },
        );
      },
    );
  }
}

Future<bool> _hasSeenOnboarding() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('has_seen_onboarding') ?? false;
}
