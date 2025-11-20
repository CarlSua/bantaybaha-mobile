import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../firebase_options.dart';

/// Centralized Firebase Realtime Database accessor configured with databaseURL.
class RealtimeDatabaseService {
  static FirebaseDatabase? _instance;

  /// Initialize the Realtime Database instance with the configured databaseURL
  /// and enable local persistence and logging for reliability and debugging.
  static Future<void> init() async {
    if (_instance != null) return;
    final String? url = DefaultFirebaseOptions.currentPlatform.databaseURL;
    _instance = url != null
        ? FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url)
        : FirebaseDatabase.instance;
    // Safe to call repeatedly
    _instance!.setLoggingEnabled(true);
  }

  /// Get the configured database instance (call init() before use).
  static FirebaseDatabase get db {
    return _instance ?? FirebaseDatabase.instance;
  }

  /// Convenience to get a reference under the configured instance.
  static DatabaseReference ref(String path) => db.ref(path);
}
