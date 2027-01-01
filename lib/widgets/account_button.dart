import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'auth_dialog.dart';

/// AppBar action showing either a "Sign in" button or the signed-in user's
/// avatar with a sign-out menu.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key, required this.authService});

  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        final user = snapshot.data;

        if (user == null) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => AuthDialog.show(context, authService),
              icon: const Icon(Icons.login, size: 18),
              label: const Text('Sign in'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
              ),
            ),
          );
        }

        return PopupMenuButton<String>(
          tooltip: 'Account',
          icon: CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.surface,
            child: _avatarChild(user),
          ),
          onSelected: (value) async {
            if (value == 'signout') {
              await authService.signOut();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signed out.')),
                );
              }
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              enabled: false,
              child: Text(
                user.email ?? user.displayName ?? 'Signed in',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<String>(
              value: 'signout',
              child: Text('Sign out'),
            ),
          ],
        );
      },
    );
  }

  Widget _avatarChild(User user) {
    final photo = user.photoURL;
    if (photo != null && photo.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          photo,
          width: 30,
          height: 30,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initial(user),
        ),
      );
    }
    return _initial(user);
  }

  Widget _initial(User user) {
    final source = user.email ?? user.displayName ?? '';
    final initial = source.isEmpty ? '?' : source.characters.first.toUpperCase();
    return Text(
      initial,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.bold,
        fontSize: 13,
      ),
    );
  }
}
