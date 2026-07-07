import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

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
/// 2. User can later link a Google account to preserve progress.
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
          final name = GuestNameGenerator.generate();
          // ponytail: fire-and-forget the Firebase update, return name immediately
          user.updateDisplayName(name).then((_) => user.reload());
          return AuthResult.success(
            UserAccount.fromFirebaseUser(user, overrideName: name),
          );
        }
        return AuthResult.success(
          UserAccount.fromFirebaseUser(_auth.currentUser!),
        );
      }
      final credential = await _auth.signInAnonymously();
      final user = credential.user!;

      // Assign a random display name to new guest accounts.
      // Return immediately with the name; persist to Firebase in background.
      final name = GuestNameGenerator.generate();
      user.updateDisplayName(name).then((_) => user.reload());

      return AuthResult.success(
        UserAccount.fromFirebaseUser(user, overrideName: name),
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
}
