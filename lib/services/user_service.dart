import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// User profile persistence helpers for reading/writing Firestore user docs.
class UserService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Collection name for users
  static const String _usersCollection = 'users';

  /// Save user data to Firestore after successful authentication
  static Future<void> saveUserToFirestore({required String phoneNumber}) async {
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

      final userDocRef = _firestore.collection(_usersCollection).doc(userId);
      final userDoc = await userDocRef.get();

      // Only create the document once with the required fields
      if (!userDoc.exists) {
        await userDocRef.set({
          'phonenumber': phoneNumber,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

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

  /// Update user's last login time
  static Future<void> updateLastLogin() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      await _firestore.collection(_usersCollection).doc(user.uid).update({
        'lastLoginAt': FieldValue.serverTimestamp(),
      });

      if (kDebugMode) {
        print('Last login time updated');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error updating last login: $e');
      }
    }
  }

  /// Get user data from Firestore
  static Future<Map<String, dynamic>?> getUserData(String userId) async {
    try {
      final doc = await _firestore
          .collection(_usersCollection)
          .doc(userId)
          .get();

      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      if (kDebugMode) {
        print('Error getting user data: $e');
      }
      return null;
    }
  }

  /// Update user profile
  static Future<void> updateUserProfile({
    String? displayName,
    String? email,
    Map<String, dynamic>? additionalData,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      Map<String, dynamic> updateData = {
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (displayName != null) updateData['displayName'] = displayName;
      if (email != null) updateData['email'] = email;
      if (additionalData != null) updateData.addAll(additionalData);

      await _firestore
          .collection(_usersCollection)
          .doc(user.uid)
          .update(updateData);

      if (kDebugMode) {
        print('User profile updated successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error updating user profile: $e');
      }
      throw Exception('Failed to update user profile: $e');
    }
  }

  /// Delete user data
  static Future<void> deleteUserData() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      await _firestore.collection(_usersCollection).doc(user.uid).delete();

      if (kDebugMode) {
        print('User data deleted successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error deleting user data: $e');
      }
      throw Exception('Failed to delete user data: $e');
    }
  }
}
