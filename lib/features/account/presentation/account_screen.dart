import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../features/settings/application/theme_provider.dart';
import '../../../features/settings/presentation/settings_screen.dart';
import '../application/account_provider.dart';
import '../application/auth_service.dart';
import '../domain/user_account.dart';

/// Account screen showing current user status and sign-in options.
///
/// - Guest users see options to link Google or Apple accounts.
/// - Linked users see their account info and can sign out.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              // Header
              Center(
                child: Text(
                  'ACCOUNT',
                  style: TextStyle(
                    color: AppTheme.hudAccent,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 4,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const Expanded(child: AccountBody()),
            ],
          ),
        ),
      ),
    );
  }
}

/// The inner content of the account screen, usable in combined views.
class AccountBody extends ConsumerWidget {
  const AccountBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeProvider);
    final accountState = ref.watch(accountProvider);

    return accountState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorView(error: AuthService.userFriendlyError(error)),
      data: (account) {
        if (account == null) {
          return const _NotSignedInView();
        }
        return _AccountView(account: account);
      },
    );
  }
}

/// Shown when the user is not signed in at all (should be rare since
/// we auto-sign-in as guest on startup).
class _NotSignedInView extends ConsumerWidget {
  const _NotSignedInView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_off_outlined, size: 48, color: AppTheme.hudText.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Text(
            'Not signed in',
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.5),
              fontSize: 14,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 24),
          _ActionButton(
            label: 'SIGN IN AS GUEST',
            icon: Icons.person_outline,
            onTap: () {
              ref.read(accountProvider.notifier).signInAsGuest();
            },
          ),
        ],
      ),
    );
  }
}

/// Main account view showing user info and link/unlink options.
class _AccountView extends ConsumerWidget {
  const _AccountView({required this.account});

  final UserAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // User avatar and name
          _UserHeader(account: account),
          const SizedBox(height: 32),

          // Status section
          _SectionLabel(text: 'STATUS'),
          const SizedBox(height: 12),
          _InfoTile(
            icon: account.isAnonymous ? Icons.person_outline : Icons.verified_user_outlined,
            label: account.isAnonymous ? 'Guest Account' : 'Linked Account',
            subtitle: account.isAnonymous
                ? 'Link an account to save your progress'
                : account.email ?? 'Account linked',
          ),
          const SizedBox(height: 24),

          // Link accounts section (shown for guest users)
          if (account.isAnonymous) ...[
            _SectionLabel(text: 'LINK ACCOUNT'),
            const SizedBox(height: 8),
            Text(
              'Link your guest account to save progress across devices',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.4),
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 12),
            if (Platform.isAndroid || Platform.isIOS)
              _ActionButton(
                label: 'LINK WITH GOOGLE',
                icon: Icons.g_mobiledata,
                onTap: () => _linkGoogle(context, ref),
              ),
            if (Platform.isIOS) ...[
              const SizedBox(height: 10),
              _ActionButton(
                label: 'LINK WITH APPLE',
                icon: Icons.apple,
                onTap: () => _linkApple(context, ref),
              ),
            ],
          ],

          // Connected accounts (shown for linked users)
          if (!account.isAnonymous) ...[
            _SectionLabel(text: 'CONNECTED'),
            const SizedBox(height: 12),
            if (account.isGoogleLinked)
              _InfoTile(
                icon: Icons.g_mobiledata,
                label: 'Google',
                subtitle: account.email ?? 'Connected',
                trailingIcon: Icons.check_circle,
                trailingColor: AppTheme.hudAccent,
              ),
            if (account.isAppleLinked)
              _InfoTile(
                icon: Icons.apple,
                label: 'Apple',
                subtitle: account.email ?? 'Connected',
                trailingIcon: Icons.check_circle,
                trailingColor: AppTheme.hudAccent,
              ),
            // Allow linking additional providers
            if (!account.isGoogleLinked && (Platform.isAndroid || Platform.isIOS)) ...[
              const SizedBox(height: 10),
              _ActionButton(
                label: 'LINK GOOGLE',
                icon: Icons.g_mobiledata,
                onTap: () => _linkGoogle(context, ref),
              ),
            ],
            if (!account.isAppleLinked && Platform.isIOS) ...[
              const SizedBox(height: 10),
              _ActionButton(
                label: 'LINK APPLE',
                icon: Icons.apple,
                onTap: () => _linkApple(context, ref),
              ),
            ],
          ],

          const SizedBox(height: 24),

          // Theme settings
          _SectionLabel(text: 'APPEARANCE'),
          const SizedBox(height: 12),
          _ThemeNavTile(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ThemeScreen()),
              );
            },
          ),

          const SizedBox(height: 32),
          if (!account.isAnonymous) ...[
            _SectionLabel(text: 'ACTIONS'),
            const SizedBox(height: 12),
            _ActionButton(
              label: 'SIGN OUT',
              icon: Icons.logout,
              isDestructive: true,
              onTap: () => _signOut(context, ref),
            ),
          ],
          const SizedBox(height: 10),
          _ActionButton(
            label: 'DELETE ACCOUNT',
            icon: Icons.delete_forever_outlined,
            isDestructive: true,
            onTap: () => _deleteAccount(context, ref),
          ),
          const SizedBox(height: 32),

          // User ID (debug info)
          Center(
            child: Text(
              'ID: ${account.uid.substring(0, 8)}...',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.2),
                fontSize: 10,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _linkGoogle(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(accountProvider.notifier).linkWithGoogle();
    if (!result.isSuccess && context.mounted) {
      _showError(context, result.error!);
    }
  }

  Future<void> _linkApple(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(accountProvider.notifier).linkWithApple();
    if (!result.isSuccess && context.mounted) {
      _showError(context, result.error!);
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await _showConfirmDialog(
      context,
      title: 'SIGN OUT',
      message: 'You will be signed out and a new guest account will be created.',
    );
    if (confirmed && context.mounted) {
      final result = await ref.read(accountProvider.notifier).signOut();
      if (!result.isSuccess && context.mounted) {
        _showError(context, result.error!);
      }
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await _showConfirmDialog(
      context,
      title: 'DELETE ACCOUNT',
      message:
          'This will permanently delete your account and all associated data. This cannot be undone.',
    );
    if (confirmed && context.mounted) {
      final result = await ref.read(accountProvider.notifier).deleteAccount();
      if (!result.isSuccess && context.mounted) {
        _showError(context, result.error!);
      }
    }
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        backgroundColor: Colors.red.shade900,
      ),
    );
  }

  Future<bool> _showConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.2)),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: AppTheme.hudAccent,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            letterSpacing: 2,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: AppTheme.hudText.withValues(alpha: 0.7),
            fontSize: 13,
            fontFamily: 'monospace',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'CANCEL',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'CONFIRM',
              style: TextStyle(
                color: Colors.red,
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

/// Displays user avatar and name at the top of the account screen.
/// Tapping the edit icon next to the name opens a dialog to change it.
class _UserHeader extends ConsumerWidget {
  const _UserHeader({required this.account});

  final UserAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        children: [
          // Avatar circle
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.hudAccent.withValues(alpha: 0.15),
              border: Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.4), width: 2),
            ),
            child: account.photoUrl != null
                ? ClipOval(
                    child: Image.network(
                      account.photoUrl!,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, e, st) => _defaultAvatar(),
                    ),
                  )
                : _defaultAvatar(),
          ),
          const SizedBox(height: 12),
          // Name with edit button
          GestureDetector(
            onTap: () => _showEditNameDialog(context, ref),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  account.name.toUpperCase(),
                  style: TextStyle(
                    color: AppTheme.hudText,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppTheme.hudText.withValues(alpha: 0.4),
                ),
              ],
            ),
          ),
          if (account.email != null) ...[
            const SizedBox(height: 4),
            Text(
              account.email!,
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.4),
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _defaultAvatar() {
    return Icon(
      account.isAnonymous ? Icons.person_outline : Icons.person,
      size: 32,
      color: AppTheme.hudAccent,
    );
  }

  Future<void> _showEditNameDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: account.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.2)),
        ),
        title: Text(
          'EDIT NAME',
          style: TextStyle(
            color: AppTheme.hudAccent,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            letterSpacing: 2,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
          style: TextStyle(
            color: AppTheme.hudText,
            fontSize: 14,
            fontFamily: 'monospace',
          ),
          cursorColor: AppTheme.hudAccent,
          decoration: InputDecoration(
            counterStyle: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.3),
              fontFamily: 'monospace',
              fontSize: 10,
            ),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(
                color: AppTheme.hudText.withValues(alpha: 0.2),
              ),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.hudAccent),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'CANCEL',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.of(context).pop(name);
              }
            },
            child: Text(
              'SAVE',
              style: TextStyle(
                color: AppTheme.hudAccent,
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (result != null && result != account.name && context.mounted) {
      final updateResult = await ref.read(accountProvider.notifier).updateName(result);
      if (!updateResult.isSuccess && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              updateResult.error ?? 'Failed to update name',
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
    }
  }
}

/// Section label matching the settings screen style.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppTheme.hudText.withValues(alpha: 0.5),
        fontSize: 12,
        fontWeight: FontWeight.bold,
        fontFamily: 'monospace',
        letterSpacing: 3,
      ),
    );
  }
}

/// Information tile displaying an icon, label, and optional subtitle.
class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.trailingIcon,
    this.trailingColor,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final IconData? trailingIcon;
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.hudAccent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.hudText.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.hudAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppTheme.hudText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: AppTheme.hudText.withValues(alpha: 0.4),
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingIcon != null)
            Icon(
              trailingIcon,
              size: 18,
              color: trailingColor ?? AppTheme.hudText.withValues(alpha: 0.3),
            ),
        ],
      ),
    );
  }
}

/// Action button matching the app's monospace style.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isDestructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? Colors.red.withValues(alpha: 0.8) : AppTheme.hudAccent;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Navigation tile for the theme picker screen.
class _ThemeNavTile extends StatelessWidget {
  const _ThemeNavTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.hudAccent.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.hudText.withValues(alpha: 0.1)),
        ),
        child: Row(
          children: [
            Icon(Icons.palette_outlined, size: 22, color: AppTheme.hudAccent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'THEME',
                    style: TextStyle(
                      color: AppTheme.hudText,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Change game colors',
                    style: TextStyle(
                      color: AppTheme.hudText.withValues(alpha: 0.4),
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: AppTheme.hudText.withValues(alpha: 0.3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error view for auth failures.
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red.withValues(alpha: 0.5)),
          const SizedBox(height: 16),
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.5),
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
