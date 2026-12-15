import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Encapsulates Firebase Authentication operations and user-friendly error mapping.
class AuthService {
  static const String _keyLastUserEmail = 'cached_last_auth_email';
  static const String _keyLastUserName = 'cached_last_auth_name';

  final FirebaseAuth _auth;

  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.userChanges();

  User? get currentUser => _auth.currentUser;

  /// Registers a new user with Email & Password and optionally sets Display Name.
  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final trimmedName = displayName?.trim() ?? '';
    if (trimmedName.isNotEmpty && credential.user != null) {
      await credential.user!.updateDisplayName(trimmedName);
      await credential.user!.reload();
    }

    await _cacheIdentity(
      email: email.trim(),
      name: trimmedName.isNotEmpty ? trimmedName : email.trim(),
    );
    return credential;
  }

  /// Signs in an existing user with Email & Password.
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = _auth.currentUser ?? credential.user;
    if (user != null) {
      await _cacheIdentity(
        email: user.email ?? email.trim(),
        name: (user.displayName?.trim().isNotEmpty == true)
            ? user.displayName!.trim()
            : (user.email ?? email.trim()),
      );
    }
    return credential;
  }

  /// Updates the signed-in user's display name in Firebase Auth.
  Future<void> updateDisplayName(String newName) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    await user.updateDisplayName(trimmed);
    await user.reload();
    await _cacheIdentity(email: user.email ?? '', name: trimmed);
  }

  /// Sends a password reset email via Firebase Auth.
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Signs out the current user.
  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> _cacheIdentity({
    required String email,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastUserEmail, email);
    await prefs.setString(_keyLastUserName, name);
  }

  /// Translates [FirebaseAuthException] codes into clear, user-friendly messages.
  static String friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address format is invalid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials and try again.';
      case 'email-already-in-use':
        return 'This email is already registered. Switch to Sign In instead.';
      case 'weak-password':
        return 'Password is too weak (must be at least 6 characters).';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is disabled. Enable it in Firebase Console -> Authentication -> Sign-in method.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
}
