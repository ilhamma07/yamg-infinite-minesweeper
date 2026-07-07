import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../leaderboard/application/leaderboard_provider.dart';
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
final accountProvider = NotifierProvider<AccountNotifier, AsyncValue<UserAccount?>>(
  AccountNotifier.new,
);

class AccountNotifier extends Notifier<AsyncValue<UserAccount?>> {
  @override
  AsyncValue<UserAccount?> build() {
    final authService = ref.watch(authServiceProvider);

    // Listen to auth state changes
    final subscription = authService.authStateChanges.listen(
      (account) {
        state = AsyncValue.data(account);
      },
      onError: (Object error, StackTrace stack) {
        state = AsyncValue.error(error, stack);
      },
    );

    // Clean up subscription when provider is disposed
    ref.onDispose(subscription.cancel);

    // Auto-sign-in as guest if no user is currently signed in.
    // This is the single canonical location for ensuring a guest exists.
    if (authService.currentUser == null) {
      signInAsGuest();
    }

    return const AsyncValue.loading();
  }

  /// Updates the current user's display name and syncs it to the leaderboard.
  Future<AuthResult> updateName(String name) async {
    final authService = ref.read(authServiceProvider);
    final result = await authService.updateDisplayName(name);
    if (result.isSuccess && result.account != null) {
      state = AsyncValue.data(result.account);

      // Sync updated name to the Firestore leaderboard entry.
      try {
        await ref.read(leaderboardServiceProvider).updateName(result.account!.uid, name);
      } catch (e) {
        debugPrint('Failed to sync leaderboard name: $e');
      }
    }
    return result;
  }

  /// Signs in as a guest (anonymous) if not already signed in.
  Future<AuthResult> signInAsGuest() async {
    final authService = ref.read(authServiceProvider);
    final result = await authService.signInAsGuest();
    if (!result.isSuccess) {
      state = AsyncValue.error(result.error!, StackTrace.current);
    }
    return result;
  }

  /// Links the current guest account with Google.
  Future<AuthResult> linkWithGoogle() async {
    final authService = ref.read(authServiceProvider);
    state = const AsyncValue.loading();
    final result = await authService.linkWithGoogle();
    if (!result.isSuccess) {
      // Restore the current user state on failure
      final currentUser = authService.currentUser;
      state = AsyncValue.data(
        currentUser != null ? UserAccount.fromFirebaseUser(currentUser) : null,
      );
    }
    return result;
  }

  /// Links the current guest account with Apple.
  Future<AuthResult> linkWithApple() async {
    final authService = ref.read(authServiceProvider);
    state = const AsyncValue.loading();
    final result = await authService.linkWithApple();
    if (!result.isSuccess) {
      final currentUser = authService.currentUser;
      state = AsyncValue.data(
        currentUser != null ? UserAccount.fromFirebaseUser(currentUser) : null,
      );
    }
    return result;
  }

  /// Signs out and creates a new guest account.
  Future<AuthResult> signOut() async {
    final authService = ref.read(authServiceProvider);
    state = const AsyncValue.loading();
    final result = await authService.signOut();
    if (result.isSuccess) {
      // Create a new guest after sign-out
      return signInAsGuest();
    }
    return result;
  }

  /// Deletes the current account and creates a new guest account.
  Future<AuthResult> deleteAccount() async {
    final authService = ref.read(authServiceProvider);
    state = const AsyncValue.loading();
    final result = await authService.deleteAccount();
    if (result.isSuccess) {
      // Create a new guest after deletion
      return signInAsGuest();
    }
    return result;
  }
}
