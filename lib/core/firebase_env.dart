import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Reads Firebase configuration from environment variables loaded via `.env`.
///
/// This replaces the generated `firebase_options.dart` from `flutterfire configure`,
/// allowing Firebase keys to be stored outside version control.
///
/// Usage:
/// 1. Copy `.env.example` to `.env`
/// 2. Fill in your Firebase project values from the Firebase Console
/// 3. Call `FirebaseEnv.init()` in `main()` before `Firebase.initializeApp()`
class FirebaseEnv {
  FirebaseEnv._();

  static bool _initialized = false;

  /// Loads the `.env` file. Must be called before accessing [options].
  static Future<void> init() async {
    await dotenv.load(fileName: '.env');
    _initialized = true;
  }

  /// Returns the [FirebaseOptions] for the current platform,
  /// constructed from environment variables.
  static FirebaseOptions get options {
    assert(_initialized, 'FirebaseEnv.init() must be called first');

    final platform = defaultTargetPlatform;

    return switch (platform) {
      TargetPlatform.android => _android,
      TargetPlatform.iOS => _ios,
      _ => kIsWeb ? _web : _android, // fallback to Android for desktop/other
    };
  }

  /// Returns the Google server client ID (OAuth Web Client ID) for
  /// Google Sign-In, or null if not configured.
  static String? get serverClientId {
    assert(_initialized, 'FirebaseEnv.init() must be called first');
    return _envOrNull('GOOGLE_SERVER_CLIENT_ID');
  }

  // ---------------------------------------------------------------------------
  // Platform-specific option builders
  // ---------------------------------------------------------------------------

  static FirebaseOptions get _android => FirebaseOptions(
    apiKey: _env('FIREBASE_ANDROID_API_KEY'),
    appId: _env('FIREBASE_ANDROID_APP_ID'),
    messagingSenderId: _env('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: _env('FIREBASE_PROJECT_ID'),
    storageBucket: _envOrNull('FIREBASE_STORAGE_BUCKET'),
  );

  static FirebaseOptions get _ios => FirebaseOptions(
    apiKey: _env('FIREBASE_IOS_API_KEY'),
    appId: _env('FIREBASE_IOS_APP_ID'),
    messagingSenderId: _env('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: _env('FIREBASE_PROJECT_ID'),
    storageBucket: _envOrNull('FIREBASE_STORAGE_BUCKET'),
    iosBundleId: _envOrNull('FIREBASE_IOS_BUNDLE_ID'),
  );

  static FirebaseOptions get _web => FirebaseOptions(
    apiKey: _env('FIREBASE_WEB_API_KEY'),
    appId: _env('FIREBASE_WEB_APP_ID'),
    messagingSenderId: _env('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: _env('FIREBASE_PROJECT_ID'),
    storageBucket: _envOrNull('FIREBASE_STORAGE_BUCKET'),
    authDomain: _envOrNull('FIREBASE_WEB_AUTH_DOMAIN'),
  );

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Reads a required env variable. Throws if missing or still a placeholder.
  static String _env(String key) {
    final value = dotenv.env[key];
    if (value == null || value.isEmpty || value.startsWith('your-')) {
      throw StateError(
        'Missing Firebase config: $key is not set in .env. '
        'See .env.example for required values.',
      );
    }
    return value;
  }

  /// Reads an optional env variable. Returns null if missing or placeholder.
  static String? _envOrNull(String key) {
    final value = dotenv.env[key];
    if (value == null || value.isEmpty || value.startsWith('your-')) {
      return null;
    }
    return value;
  }
}
