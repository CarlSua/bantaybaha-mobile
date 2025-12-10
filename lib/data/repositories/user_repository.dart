import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../datasources/firestore_datasource.dart';

/// Repository for user-related operations.
class UserRepository {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Save user data to Firestore after successful authentication.
  Future<void> saveUserToFirestore({required String phoneNumber}) async {
    try {
      final user = _auth.currentUser;
      String userId;

      // Handle development mode - create mock user if no authenticated user
      if (user == null) {
        userId = 'dev_user_${DateTime.now().millisecondsSinceEpoch}';
        if (kDebugMode) {
          print('Development mode: Using mock user ID: $userId');
        }
      } else {
        userId = user.uid;
      }

      await FirestoreDataSource.saveUser(
        userId: userId,
        phoneNumber: phoneNumber,
      );

      if (kDebugMode) {
        print('Ensured user doc exists in Firestore: users/$userId');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error saving user to Firestore: $e');
      }
      throw Exception('Failed to save user data: $e');
    }
  }

  /// Update user's last login time.
  Future<void> updateLastLogin() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      await FirestoreDataSource.updateLastLogin(user.uid);

      if (kDebugMode) {
        print('Last login time updated');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error updating last login: $e');
      }
    }
  }

  /// Get user data from Firestore.
  Future<Map<String, dynamic>?> getUserData(String userId) async {
    try {
      return await FirestoreDataSource.getUserData(userId);
    } catch (e) {
      if (kDebugMode) {
        print('Error getting user data: $e');
      }
      return null;
    }
  }
}

