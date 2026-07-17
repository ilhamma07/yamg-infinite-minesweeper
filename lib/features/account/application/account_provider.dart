import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../daily/application/daily_history_provider.dart';
import '../../game/application/high_score_provider.dart';
import '../../game/application/inventory_provider.dart';
import '../../game/application/save_game_provider.dart';
import '../../leaderboard/application/leaderboard_provider.dart';
import '../../profile/application/stats_provider.dart';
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
    // Optimistic update: show the new name immediately.
    final previous = state;
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(UserAccount(
        uid: current.uid,
        isAnonymous: current.isAnonymous,
        displayName: name,
        email: current.email,
        photoUrl: current.photoUrl,
        linkedProviders: current.linkedProviders,
      ));
    }

    final authService = ref.read(authServiceProvider);
    final result = await authService.updateDisplayName(name);
    if (result.isSuccess && result.account != null) {
      state = AsyncValue.data(result.account);

      // Sync updated name to the Firestore leaderboard entry (fire-and-forget).
      ref.read(leaderboardServiceProvider).updateName(result.account!.uid, name).catchError((e) {
        debugPrint('Failed to sync leaderboard name: $e');
      });
    } else {
      // Revert on failure.
      state = previous;
    }
    return result;
  }

  /// Signs in as a guest (anonymous) if not already signed in.
  Future<AuthResult> signInAsGuest() async {
    final authService = ref.read(authServiceProvider);
    final result = await authService.signInAsGuest();
    if (!result.isSuccess) {
      state = AsyncValue.error(result.error!, StackTrace.current);
    } else if (result.account != null) {
      state = AsyncValue.data(result.account);
    }
    return result;
  }

  /// Links the current guest account with Google.
  /// If the Google account already exists, signs into it and restores
  /// that account's leaderboard data (name, high score) locally.
  Future<AuthResult> linkWithGoogle() async {
    final authService = ref.read(authServiceProvider);
    final previousUid = authService.currentUser?.uid;
    state = const AsyncValue.loading();
    final result = await authService.linkWithGoogle();
    if (!result.isSuccess) {
      // Restore the current user state on failure
      final currentUser = authService.currentUser;
      state = AsyncValue.data(
        currentUser != null ? UserAccount.fromFirebaseUser(currentUser) : null,
      );
    } else if (result.account != null && result.account!.uid != previousUid) {
      // Signed into an existing Google account (different UID).
      // Restore that account's leaderboard data locally.
      try {
        final lbService = ref.read(leaderboardServiceProvider);
        final entry = await lbService.getUserEntry(result.account!.uid);
        if (entry != null) {
          await ref.read(highScoreProvider.notifier).restore(entry.score);
        }
        // Restore inventory from users/{uid} collection.
        final inventory = await lbService.getUserInventory(result.account!.uid);
        if (inventory.hints > 0 || inventory.lives > 0) {
          await ref.read(inventoryProvider.notifier).restore(
            hints: inventory.hints,
            lives: inventory.lives,
          );
        }
        // Restore daily challenge completion state from Firestore.
        if (await lbService.hasDailyEntry(result.account!.uid)) {
          await ref.read(dailyCompletedProvider.notifier).markCompleted();
        }
        // Restore lifetime summary stats from users/{uid}.
        final stats = await lbService.getUserStats(result.account!.uid);
        if (stats != null) {
          await ref.read(statsProvider.notifier).restore(stats);
        }
        // Restore daily challenge history.
        final dh = await lbService.getDailyHistory(result.account!.uid);
        if (dh != null) {
          await ref.read(dailyHistoryProvider.notifier).restore(dh);
        }
      } catch (e) {
        debugPrint('Failed to restore leaderboard data: $e');
      }
      state = AsyncValue.data(result.account);
    } else if (result.account != null) {
      // Same UID — guest account was linked in place.
      state = AsyncValue.data(result.account);
    }
    return result;
  }

  /// Signs out and creates a new guest account.
  /// Clears local high score and inventory but keeps the online leaderboard entry.
  Future<AuthResult> signOut() async {
    final authService = ref.read(authServiceProvider);
    state = const AsyncValue.loading();

    // Only clear local data — keep the leaderboard entry online.
    await _clearLocalData();

    final result = await authService.signOut();
    if (result.isSuccess) {
      // Create a new guest after sign-out
      return signInAsGuest();
    }
    // Sign-out failed — restore state so UI escapes loading.
    final currentUser = authService.currentUser;
    state = AsyncValue.data(
      currentUser != null ? UserAccount.fromFirebaseUser(currentUser) : null,
    );
    return result;
  }

  /// Deletes the current account and creates a new guest account.
  /// Removes the user's leaderboard entry and clears local data.
  Future<AuthResult> deleteAccount() async {
    final authService = ref.read(authServiceProvider);
    final uid = authService.currentUser?.uid;
    state = const AsyncValue.loading();

    // Delete online data + local data first (requires a valid auth token,
    // which is gone after the Auth account is deleted).
    if (uid != null) {
      try {
        await ref.read(leaderboardServiceProvider).deleteEntry(uid);
      } catch (e) {
        debugPrint('Failed to delete leaderboard entry: $e');
      }
    }
    await _clearLocalData();

    final result = await authService.deleteAccount();
    if (result.isSuccess) {
      // Create a new guest after deletion.
      return signInAsGuest();
    }

    // Auth deletion failed (e.g. requires-recent-login) but the data is
    // already gone. Do NOT keep the user on the now-empty account — sign
    // them out and drop to a fresh guest so state stays consistent.
    await authService.signOut();
    return signInAsGuest();
  }

  /// Resets local high score and inventory.
  Future<void> _clearLocalData() async {
    try {
      await ref.read(highScoreProvider.notifier).reset();
    } catch (e) {
      debugPrint('Failed to reset local high score: $e');
    }
    try {
      await ref.read(inventoryProvider.notifier).reset();
    } catch (e) {
      debugPrint('Failed to reset inventory: $e');
    }
    try {
      await ref.read(dailySaveProvider.notifier).clear();
      await ref.read(dailyCompletedProvider.notifier).reset();
    } catch (e) {
      debugPrint('Failed to reset daily challenge: $e');
    }
    try {
      await ref.read(statsProvider.notifier).reset();
    } catch (e) {
      debugPrint('Failed to reset profile stats: $e');
    }
    try {
      await ref.read(dailyHistoryProvider.notifier).reset();
    } catch (e) {
      debugPrint('Failed to reset daily history: $e');
    }
  }
}
