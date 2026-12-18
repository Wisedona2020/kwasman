import 'package:firebase_auth/firebase_auth.dart';

/// Decides who may open the admin dashboard.
///
/// The allowlist is deliberately client-side *and* must be mirrored in
/// Firestore security rules — a client check alone is not a security boundary.
/// See README "Admin access" for the rules snippet.
class AdminService {
  const AdminService();

  /// Emails allowed to manage listings. Add the shop owner's address here.
  ///
  /// Must mirror the allowlist in `firestore.rules` — that file is the real
  /// security boundary, this one only hides the UI.
  static const Set<String> adminEmails = <String>{
    // TODO: replace with the owner's real Google account, then redeploy rules.
    'REPLACE_WITH_OWNER_GOOGLE_ACCOUNT@gmail.com',
  };

  /// True while the allowlist still holds the unedited placeholder, which means
  /// no real account can be an admin yet.
  static bool get isUnconfigured =>
      adminEmails.any((e) => e.startsWith('REPLACE_WITH_'));

  bool isAdmin(User? user) {
    final email = user?.email?.toLowerCase();
    if (email == null) return false;
    // Never grant admin off a placeholder entry.
    if (isUnconfigured) return false;
    return adminEmails.contains(email);
  }
}
