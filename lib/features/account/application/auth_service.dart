import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../domain/guest_name_generator.dart';
import '../domain/user_account.dart';

/// Result wrapper for auth operations.
class AuthResult {
  const AuthResult.success(this.account) : error = null, isSuccess = true;
  const AuthResult.failure(this.error) : account = null, isSuccess = false;

  final UserAccount? account;
  final String? error;
  final bool isSuccess;
}

/// Service handling all Firebase Authentication operations.
///
/// Flow:
/// 1. On first launch, automatically signs in anonymously (guest).
/// 2. User can later link a Google or Apple account to preserve progress.
/// 3. If the user already has a linked account, they stay signed in.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  /// Mutex for signInAsGuest to prevent duplicate anonymous accounts.
  Future<AuthResult>? _guestSignInFuture;

  /// The currently signed-in Firebase user, or null.
  User? get currentUser => _auth.currentUser;

  /// Stream of auth state changes mapped to [UserAccount].
  Stream<UserAccount?> get authStateChanges {
    return _auth.authStateChanges().map((user) {
      return user != null ? UserAccount.fromFirebaseUser(user) : null;
    });
  }

  // ---------------------------------------------------------------------------
  // Guest (Anonymous) Sign-In
  // ---------------------------------------------------------------------------

  /// Signs in anonymously. If already signed in, returns the current user.
  ///
  /// Concurrent calls are coalesced — only one sign-in request is in-flight
  /// at a time.
  Future<AuthResult> signInAsGuest() {
    // Coalesce concurrent calls into a single future
    _guestSignInFuture ??= _doSignInAsGuest().whenComplete(() {
      _guestSignInFuture = null;
    });
    return _guestSignInFuture!;
  }

  Future<AuthResult> _doSignInAsGuest() async {
    try {
      if (_auth.currentUser != null) {
        final user = _auth.currentUser!;
        // Backfill a display name for existing guest accounts that don't
        // have one yet (created before the name generator was added).
        if (user.isAnonymous && (user.displayName == null || user.displayName!.isEmpty)) {
          await user.updateDisplayName(GuestNameGenerator.generate());
          await user.reload();
        }
        return AuthResult.success(
          UserAccount.fromFirebaseUser(_auth.currentUser!),
        );
      }
      final credential = await _auth.signInAnonymously();
      final user = credential.user!;

      // Assign a random display name to new guest accounts.
      await user.updateDisplayName(GuestNameGenerator.generate());
      await user.reload();

      return AuthResult.success(
        UserAccount.fromFirebaseUser(_auth.currentUser!),
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(e.message ?? 'Failed to sign in as guest');
    } catch (e) {
      return AuthResult.failure('Failed to sign in as guest: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Display Name
  // ---------------------------------------------------------------------------

  /// Updates the current user's display name.
  Future<AuthResult> updateDisplayName(String name) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return const AuthResult.failure('No user is signed in');
      }
      await user.updateDisplayName(name);
      await user.reload();
      return AuthResult.success(
        UserAccount.fromFirebaseUser(_auth.currentUser!),
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(e.message ?? 'Failed to update name');
    } catch (e) {
      return AuthResult.failure('Failed to update name: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Google Sign-In / Link
  // ---------------------------------------------------------------------------

  /// Links the current anonymous account with a Google account.
  /// If the user is not anonymous, this performs a regular Google sign-in.
  Future<AuthResult> linkWithGoogle() async {
    try {
      final googleSignIn = GoogleSignIn.instance;
      final googleUser = await googleSignIn.authenticate();

      final idToken = googleUser.authentication.idToken;
      final credential = GoogleAuthProvider.credential(idToken: idToken);

      return _linkOrSignIn(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const AuthResult.failure('Google sign-in was cancelled');
      }
      return AuthResult.failure('Failed to link Google account: ${e.code}');
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(e.message ?? 'Failed to link Google account');
    } catch (e) {
      return AuthResult.failure('Failed to link Google account: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Apple Sign-In / Link
  // ---------------------------------------------------------------------------

  /// Links the current anonymous account with an Apple account.
  Future<AuthResult> linkWithApple() async {
    try {
      // Generate a nonce for security
      final rawNonce = _generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: nonce,
      );

      final oauthCredential = OAuthProvider(
        'apple.com',
      ).credential(idToken: appleCredential.identityToken, rawNonce: rawNonce);

      return _linkOrSignIn(oauthCredential);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return const AuthResult.failure('Apple sign-in was cancelled');
      }
      return AuthResult.failure(e.message);
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(e.message ?? 'Failed to link Apple account');
    } catch (e) {
      return AuthResult.failure('Failed to link Apple account: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Sign Out
  // ---------------------------------------------------------------------------

  /// Signs out the current user.
  ///
  /// The caller (AccountNotifier) is responsible for creating a new guest
  /// account after sign-out if needed.
  Future<AuthResult> signOut() async {
    try {
      await _auth.signOut();
      return const AuthResult.success(null);
    } catch (e) {
      return AuthResult.failure('Failed to sign out: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Account Deletion
  // ---------------------------------------------------------------------------

  /// Deletes the current account.
  ///
  /// The caller (AccountNotifier) is responsible for creating a new guest
  /// account after deletion if needed.
  Future<AuthResult> deleteAccount() async {
    try {
      await _auth.currentUser?.delete();
      return const AuthResult.success(null);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return const AuthResult.failure('Please sign in again before deleting your account');
      }
      return AuthResult.failure(e.message ?? 'Failed to delete account');
    } catch (e) {
      return AuthResult.failure('Failed to delete account: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Error message helpers
  // ---------------------------------------------------------------------------

  /// Maps Firebase Auth error codes to user-friendly messages.
  static String userFriendlyError(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'user-not-found' => 'Account not found',
        'wrong-password' => 'Incorrect password',
        'email-already-in-use' => 'This email is already in use',
        'credential-already-in-use' => 'This account is already linked to another user',
        'requires-recent-login' => 'Please sign in again before making this change',
        'network-request-failed' => 'Network error. Check your connection and try again',
        'too-many-requests' => 'Too many attempts. Please try again later',
        'operation-not-allowed' => 'This sign-in method is not enabled',
        'user-disabled' => 'This account has been disabled',
        _ => 'Something went wrong. Please try again',
      };
    }
    return 'Something went wrong. Please try again';
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Links a credential to the current anonymous user, or signs in directly
  /// if the user is not anonymous.
  ///
  /// If linking fails because the credential is already in use, it will
  /// sign in with that credential instead (merging scenario).
  Future<AuthResult> _linkOrSignIn(AuthCredential credential) async {
    final user = _auth.currentUser;

    if (user != null && user.isAnonymous) {
      try {
        final result = await user.linkWithCredential(credential);
        return AuthResult.success(UserAccount.fromFirebaseUser(result.user!));
      } on FirebaseAuthException catch (e) {
        // If the credential is already linked to another account,
        // sign in with that account instead.
        if (e.code == 'credential-already-in-use') {
          debugPrint('Credential already in use, signing in with existing account');
          final result = await _auth.signInWithCredential(credential);
          return AuthResult.success(UserAccount.fromFirebaseUser(result.user!));
        }
        rethrow;
      }
    }

    // Not anonymous — just sign in
    final result = await _auth.signInWithCredential(credential);
    return AuthResult.success(UserAccount.fromFirebaseUser(result.user!));
  }

  /// Generates a cryptographically secure random nonce.
  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  /// Returns the SHA-256 hash of [input].
  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}
