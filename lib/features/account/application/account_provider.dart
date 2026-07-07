import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/user_account.dart';
import 'auth_service.dart';

/// Provides the singleton [AuthService] instance.
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

/// Manages the current user account state and auth operations.
///
/// This is the main provider that UI should interact with for auth operations.
/// Auto-signs in as guest on initialization if no user is signed in.
final accountProvider =
    StateNotifierProvider<AccountNotifier, AsyncValue<UserAccount?>>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AccountNotifier(authService);
});

class AccountNotifier extends StateNotifier<AsyncValue<UserAccount?>> {
  AccountNotifier(this._authService) : super(const AsyncValue.loading()) {
    _init();
  }

  final AuthService _authService;
  StreamSubscription<UserAccount?>? _subscription;

  void _init() {
    // Listen to auth state changes
    _subscription = _authService.authStateChanges.listen(
      (account) {
        state = AsyncValue.data(account);
      },
      onError: (Object error, StackTrace stack) {
        state = AsyncValue.error(error, stack);
      },
    );

    // Auto-sign-in as guest if no user is currently signed in.
    // This is the single canonical location for ensuring a guest exists.
    if (_authService.currentUser == null) {
      signInAsGuest();
    }
  }

  /// Signs in as a guest (anonymous) if not already signed in.
  Future<AuthResult> signInAsGuest() async {
    final result = await _authService.signInAsGuest();
    if (!result.isSuccess) {
      state = AsyncValue.error(result.error!, StackTrace.current);
    }
    return result;
  }

  /// Links the current guest account with Google.
  Future<AuthResult> linkWithGoogle() async {
    state = const AsyncValue.loading();
    final result = await _authService.linkWithGoogle();
    if (!result.isSuccess) {
      // Restore the current user state on failure
      final currentUser = _authService.currentUser;
      state = AsyncValue.data(
        currentUser != null
            ? UserAccount.fromFirebaseUser(currentUser)
            : null,
      );
    }
    return result;
  }

  /// Links the current guest account with Apple.
  Future<AuthResult> linkWithApple() async {
    state = const AsyncValue.loading();
    final result = await _authService.linkWithApple();
    if (!result.isSuccess) {
      final currentUser = _authService.currentUser;
      state = AsyncValue.data(
        currentUser != null
            ? UserAccount.fromFirebaseUser(currentUser)
            : null,
      );
    }
    return result;
  }

  /// Signs out and creates a new guest account.
  Future<AuthResult> signOut() async {
    state = const AsyncValue.loading();
    final result = await _authService.signOut();
    if (result.isSuccess) {
      // Create a new guest after sign-out
      return signInAsGuest();
    }
    return result;
  }

  /// Deletes the current account and creates a new guest account.
  Future<AuthResult> deleteAccount() async {
    state = const AsyncValue.loading();
    final result = await _authService.deleteAccount();
    if (result.isSuccess) {
      // Create a new guest after deletion
      return signInAsGuest();
    }
    return result;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
