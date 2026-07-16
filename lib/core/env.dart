import 'package:envied/envied.dart';

part 'env.g.dart';

/// Environment variables loaded from `.env` at build time via `envied`.
///
/// Run `dart run build_runner build` after changing `.env` to regenerate.
@Envied(path: '.env', obfuscate: true)
abstract class Env {
  // --- Common ---
  @EnviedField(varName: 'FIREBASE_PROJECT_ID')
  static final String firebaseProjectId = _Env.firebaseProjectId;

  @EnviedField(varName: 'FIREBASE_STORAGE_BUCKET', defaultValue: '')
  static final String firebaseStorageBucket = _Env.firebaseStorageBucket;

  @EnviedField(varName: 'FIREBASE_MESSAGING_SENDER_ID')
  static final String firebaseMessagingSenderId =
      _Env.firebaseMessagingSenderId;

  // --- Android ---
  @EnviedField(varName: 'FIREBASE_ANDROID_API_KEY')
  static final String firebaseAndroidApiKey = _Env.firebaseAndroidApiKey;

  @EnviedField(varName: 'FIREBASE_ANDROID_APP_ID')
  static final String firebaseAndroidAppId = _Env.firebaseAndroidAppId;

  // --- iOS ---
  @EnviedField(varName: 'FIREBASE_IOS_API_KEY')
  static final String firebaseIosApiKey = _Env.firebaseIosApiKey;

  @EnviedField(varName: 'FIREBASE_IOS_APP_ID')
  static final String firebaseIosAppId = _Env.firebaseIosAppId;

  @EnviedField(varName: 'FIREBASE_IOS_BUNDLE_ID', defaultValue: '')
  static final String firebaseIosBundleId = _Env.firebaseIosBundleId;

  // --- Web (optional) ---
  @EnviedField(varName: 'FIREBASE_WEB_API_KEY', defaultValue: '')
  static final String firebaseWebApiKey = _Env.firebaseWebApiKey;

  @EnviedField(varName: 'FIREBASE_WEB_APP_ID', defaultValue: '')
  static final String firebaseWebAppId = _Env.firebaseWebAppId;

  @EnviedField(varName: 'FIREBASE_WEB_AUTH_DOMAIN', defaultValue: '')
  static final String firebaseWebAuthDomain = _Env.firebaseWebAuthDomain;

  // --- Google Sign-In ---
  @EnviedField(varName: 'GOOGLE_SERVER_CLIENT_ID', defaultValue: '')
  static final String googleServerClientId = _Env.googleServerClientId;
}
