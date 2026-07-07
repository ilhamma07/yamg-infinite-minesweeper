import 'package:firebase_auth/firebase_auth.dart';

/// Represents the linked provider types.
enum AccountProvider { anonymous, google }

/// Domain model wrapping a Firebase User into app-specific account info.
class UserAccount {
  const UserAccount({
    required this.uid,
    required this.isAnonymous,
    this.displayName,
    this.email,
    this.photoUrl,
    this.linkedProviders = const [],
  });

  /// Creates a [UserAccount] from a Firebase [User].
  /// [overrideName] sets the display name immediately without waiting
  /// for Firebase to round-trip (used during guest account creation).
  factory UserAccount.fromFirebaseUser(User user, {String? overrideName}) {
    final providers = <AccountProvider>[];
    for (final info in user.providerData) {
      switch (info.providerId) {
        case 'google.com':
          providers.add(AccountProvider.google);
      }
    }
    if (providers.isEmpty && user.isAnonymous) {
      providers.add(AccountProvider.anonymous);
    }

    return UserAccount(
      uid: user.uid,
      isAnonymous: user.isAnonymous,
      displayName: overrideName ?? user.displayName,
      email: user.email,
      photoUrl: user.photoURL,
      linkedProviders: providers,
    );
  }

  final String uid;
  final bool isAnonymous;
  final String? displayName;
  final String? email;
  final String? photoUrl;
  final List<AccountProvider> linkedProviders;

  /// Whether the user has linked a Google account.
  bool get isGoogleLinked => linkedProviders.contains(AccountProvider.google);

  /// A display-friendly name, falling back to "Guest" for anonymous users.
  String get name => displayName ?? (isAnonymous ? 'Guest' : 'Player');
}
