import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';
import '../utils/text_utils.dart';

/// Authentication service backed by FirebaseAuth for phone-based authentication.
///
/// This service maintains a resend cooldown and exposes auth state updates.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static String? _verificationId;
  static int? _forceResendToken;
  static Timer? _resendTimer;
  static int _resendCountdown = 0;

  static const bool _devBypassEnabled = false;
  static bool get _isDevelopmentMode => _devBypassEnabled && kDebugMode;
  static bool _didConfigureAuthSettings = false;

  static final ValueNotifier<int> resendCountdownNotifier = ValueNotifier<int>(
    0,
  );

  // Get current user
  static User? get currentUser => _auth.currentUser;

  // Check if user is authenticated
  static bool get isAuthenticated => currentUser != null;

  // Auth state changes stream
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Get stored verification ID
  static String? get verificationId => _verificationId;

  // Get resend countdown
  static int get resendCountdown => _resendCountdown;

  // Check if resend is available
  static bool get canResend => _resendCountdown == 0;

  static Future<void> _configureAuthSettings() async {
    if (_didConfigureAuthSettings) return;
    await _auth.setSettings(forceRecaptchaFlow: false);
    _didConfigureAuthSettings = true;
  }

  static Future<void> _handleAutoVerification(
    PhoneAuthCredential credential,
    Completer<String?> completer,
  ) async {
    try {
      await _auth.signInWithCredential(credential);
      _clearVerificationSession();
      _clearResendTimer();
      if (!completer.isCompleted) {
        completer.complete('Auto-verified');
      }
    } on FirebaseAuthException catch (e) {
      final message = _getErrorMessage(e.code);
      if (!completer.isCompleted) {
        completer.completeError(message);
      }
    } catch (_) {
      if (!completer.isCompleted) {
        completer.completeError(
          'Auto verification failed. Please enter the code manually.',
        );
      }
    }
  }

  static void _clearVerificationSession() {
    _verificationId = null;
    _forceResendToken = null;
  }

  /// Send OTP to the provided phone number with comprehensive error handling.
  static Future<String?> sendOTP(String phoneNumber) async {
    try {
      // Development mode bypass
      if (_isDevelopmentMode) {
        if (kDebugMode) {
          print('Development mode: Simulating OTP send to $phoneNumber');
        }
        _verificationId =
            'dev_verification_id_${DateTime.now().millisecondsSinceEpoch}';
        _startResendCountdown();
        return 'OTP sent successfully (Development Mode)';
      }

      await _configureAuthSettings();

      // Format phone number (add +63 for Philippines if not present)
      String formattedPhone = TextUtils.formatPhoneNumber(phoneNumber);

      if (kDebugMode) {
        print('Sending OTP to: $formattedPhone');
      }

      final completer = Completer<String?>();

      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        timeout: const Duration(seconds: AppConstants.otpResendCooldownSeconds),
        forceResendingToken: _forceResendToken,
        verificationCompleted: (PhoneAuthCredential credential) =>
            _handleAutoVerification(credential, completer),
        verificationFailed: (FirebaseAuthException e) {
          if (kDebugMode) {
            print('Verification failed: ${e.message}');
            print('Error code: ${e.code}');
          }
          _clearVerificationSession();
          _clearResendTimer();
          String errorMessage = _getErrorMessage(e.code);
          if (!completer.isCompleted) {
            completer.completeError(errorMessage);
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (kDebugMode) {
            print('Code sent successfully. Verification ID: $verificationId');
          }
          _verificationId = verificationId;
          _forceResendToken = resendToken;
          _startResendCountdown();
          if (!completer.isCompleted) {
            completer.complete('OTP sent successfully');
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (kDebugMode) {
            print('Code auto-retrieval timeout: $verificationId');
          }
          _verificationId = verificationId;
          if (!completer.isCompleted) {
            completer.complete(
              'SMS auto-retrieval timed out. Please enter the code manually.',
            );
          }
        },
      );

      return await completer.future;
    } catch (e) {
      if (kDebugMode) {
        print('Error sending OTP: $e');
      }
      throw Exception('Failed to send OTP: $e');
    }
  }

  /// Verify OTP code with comprehensive error handling.
  static Future<UserCredential?> verifyOTP(
    String verificationId,
    String otpCode,
  ) async {
    try {
      // Development mode bypass — accept dev verification IDs
      if (_isDevelopmentMode && verificationId.startsWith('dev_')) {
        if (kDebugMode) {
          print(
            'Development mode: auto-signing in anonymously for dev verification id',
          );
        }
        UserCredential userCredential = await _auth.signInAnonymously();
        _clearVerificationSession();
        _clearResendTimer();
        return userCredential;
      }

      if (verificationId.isEmpty || otpCode.isEmpty) {
        throw Exception('Verification ID and OTP code are required');
      }

      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpCode,
      );

      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      if (kDebugMode) {
        print(
          'OTP verification successful for user: ${userCredential.user?.uid}',
        );
      }

      _clearVerificationSession();
      _clearResendTimer();
      return userCredential;
    } catch (e) {
      if (kDebugMode) {
        print('Error verifying OTP: $e');
      }

      if (e is FirebaseAuthException) {
        String errorMessage = _getErrorMessage(e.code);
        throw Exception(errorMessage);
      }

      throw Exception('Invalid OTP code. Please try again.');
    }
  }

  /// Resend OTP with cooldown protection.
  static Future<String?> resendOTP(String phoneNumber) async {
    if (!canResend) {
      throw Exception('Please wait $_resendCountdown seconds before resending');
    }

    try {
      return await sendOTP(phoneNumber);
    } catch (e) {
      if (kDebugMode) {
        print('Error resending OTP: $e');
      }
      throw Exception('Failed to resend OTP: $e');
    }
  }

  /// Sign out user.
  static Future<void> signOut() async {
    try {
      await _auth.signOut();
      _clearVerificationSession();
      _clearResendTimer();
      if (kDebugMode) {
        print('User signed out successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error signing out: $e');
      }
      throw Exception('Failed to sign out');
    }
  }

  /// Delete user account.
  static Future<void> deleteAccount() async {
    try {
      await currentUser?.delete();
      _clearVerificationSession();
      _clearResendTimer();
      if (kDebugMode) {
        print('User account deleted successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error deleting account: $e');
      }
      throw Exception('Failed to delete account');
    }
  }

  /// Get user phone number.
  static String? get userPhoneNumber => currentUser?.phoneNumber;

  /// Get user UID.
  static String? get userUID => currentUser?.uid;

  /// Get user-friendly error messages.
  static String _getErrorMessage(String errorCode) {
    switch (errorCode) {
      case 'too-many-requests':
        return 'Too many attempts. Please wait 1-2 hours and try again.';
      case 'invalid-phone-number':
        return 'Invalid phone number format. Please check and try again.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      case 'app-not-authorized':
        return 'App not authorized. Please check Firebase configuration.';
      case 'invalid-verification-code':
        return 'Invalid verification code. Please try again.';
      case 'invalid-verification-id':
        return 'Verification session expired. Please request a new code.';
      case 'session-expired':
        return 'Verification session expired. Please request a new code.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return 'An error occurred. Please try again.';
    }
  }

  /// Start resend countdown timer.
  static void _startResendCountdown() {
    _clearResendTimer();
    _resendCountdown = AppConstants.otpResendCooldownSeconds;

    resendCountdownNotifier.value = _resendCountdown;

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _resendCountdown--;
      resendCountdownNotifier.value = _resendCountdown;
      if (_resendCountdown <= 0) {
        _clearResendTimer();
      }
    });
  }

  /// Clear resend timer.
  static void _clearResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = null;
    _resendCountdown = 0;
    resendCountdownNotifier.value = 0;
  }

  /// Dispose resources.
  static void dispose() {
    _clearResendTimer();
    _clearVerificationSession();
  }
}
