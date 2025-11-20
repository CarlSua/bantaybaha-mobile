import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../constants.dart';

/// Authentication utilities backed by `FirebaseAuth` for phone-based auth.
///
/// This service maintains a resend cooldown and exposes auth state updates.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static String? _verificationId;
  static Timer? _resendTimer;
  static int _resendCountdown = 0;

  // Development mode flag - set to true to bypass phone verification
  // WARNING: Ensure this is false in production builds.
  static const bool _isDevelopmentMode = true;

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

  /// Send OTP to the provided phone number with comprehensive error handling.
  static Future<String?> sendOTP(String phoneNumber) async {
    try {
      // Development mode bypass — NOTE: we no longer require kDebugMode so this works on emulator/profile builds
      if (_isDevelopmentMode) {
        if (kDebugMode) {
          print('Development mode: Simulating OTP send to $phoneNumber');
        }
        _verificationId =
            'dev_verification_id_${DateTime.now().millisecondsSinceEpoch}';
        // Start the resend cooldown as if a code was sent
        _startResendCountdown();
        return 'OTP sent successfully (Development Mode)';
      }

      // Format phone number (add +63 for Philippines if not present)
      String formattedPhone = _formatPhoneNumber(phoneNumber);

      if (kDebugMode) {
        print('Sending OTP to: $formattedPhone');
      }

      final completer = Completer<String?>();

      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        verificationCompleted: (PhoneAuthCredential credential) {
          // Auto-verification completed (Android only)
          if (kDebugMode) {
            print('Auto-verification completed');
          }
          completer.complete('Auto-verified');
        },
        verificationFailed: (FirebaseAuthException e) {
          if (kDebugMode) {
            print('Verification failed: ${e.message}');
            print('Error code: ${e.code}');
          }

          // Handle specific error cases with user-friendly messages
          String errorMessage = _getErrorMessage(e.code);
          completer.completeError(errorMessage);
        },
        codeSent: (String verificationId, int? resendToken) {
          if (kDebugMode) {
            print('Code sent successfully. Verification ID: $verificationId');
          }
          _verificationId = verificationId;
          _startResendCountdown();
          completer.complete('OTP sent successfully');
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (kDebugMode) {
            print('Code auto-retrieval timeout: $verificationId');
          }
          _verificationId = verificationId;
          _startResendCountdown();
          completer.complete('OTP sent successfully');
        },
        timeout: const Duration(seconds: AppConstants.otpResendCooldownSeconds),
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
        // Create a dev session — sign in anonymously so callers get a real UserCredential
        UserCredential userCredential = await _auth.signInAnonymously();

        // Clear resend timer on successful verification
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

      // Clear resend timer on successful verification
      _clearResendTimer();

      return userCredential;
    } catch (e) {
      if (kDebugMode) {
        print('Error verifying OTP: $e');
      }

      // Handle specific Firebase Auth errors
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

  /// Format phone number for Philippines.
  static String _formatPhoneNumber(String phoneNumber) {
    String formattedPhone = phoneNumber.trim();

    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.startsWith('0')) {
        // Remove leading 0 and add +63
        formattedPhone = '+63${formattedPhone.substring(1)}';
      } else if (formattedPhone.startsWith('63')) {
        // Add + prefix
        formattedPhone = '+$formattedPhone';
      } else {
        // Assume it's a local number, add +63
        formattedPhone = '+63$formattedPhone';
      }
    }

    return formattedPhone;
  }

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

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _resendCountdown--;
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
  }

  /// Dispose resources.
  static void dispose() {
    _clearResendTimer();
  }
}
