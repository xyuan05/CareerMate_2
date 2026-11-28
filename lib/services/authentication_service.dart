import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../core/constants/supabase_config.dart';
import '../core/errors/app_exception.dart';
import '../models/app_user.dart';

/// What happened in Supabase Auth that the app needs to react to.
enum AuthEventKind { signedIn, signedOut, passwordRecovery, other }

class AuthEvent {
  const AuthEvent(this.kind, this.user, {this.sessionExpired = false});

  final AuthEventKind kind;
  final AppUser? user;

  /// The restored session's access token has already expired and must be renewed
  /// before the backend will accept it.
  final bool sessionExpired;
}

/// AuthenticationService (Class Diagram, Section 4.3). Registration, login, logout and
/// password recovery are handled by Supabase Auth, so passwords are never stored as
/// readable text by CareerMate (NFR07).
class AuthenticationService {
  AuthenticationService(this._auth);

  final sb.GoTrueClient _auth;

  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  Stream<AuthEvent> authEvents() => _auth.onAuthStateChange.map((state) {
    final kind = switch (state.event) {
      sb.AuthChangeEvent.passwordRecovery => AuthEventKind.passwordRecovery,
      sb.AuthChangeEvent.signedOut => AuthEventKind.signedOut,
      sb.AuthChangeEvent.signedIn ||
      sb.AuthChangeEvent.initialSession => AuthEventKind.signedIn,
      _ => AuthEventKind.other,
    };
    return AuthEvent(
      kind,
      _toAppUser(state.session?.user),
      sessionExpired: state.session?.isExpired ?? false,
    );
  });

  /// Renews the access token with the saved refresh token. Returns false when the
  /// login can no longer be renewed (it expired or was revoked).
  Future<bool> refreshSession() async {
    try {
      final res = await _auth.refreshSession();
      return res.session != null;
    } catch (_) {
      return false;
    }
  }

  /// FR01. Email confirmation is switched off in Supabase Auth, so the new user is
  /// signed in straight away, the same as after logging in.
  Future<void> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
      );
      if (res.session == null) {
        await _auth.signInWithPassword(email: email.trim(), password: password);
      }
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// FR02
  Future<void> login({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// FR03: Supabase emails a reset link that opens the app's Set New Password screen.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: SupabaseConfig.authRedirectUrl,
      );
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// FR03: sets the new password after the user opened the reset link.
  Future<void> updatePassword(String newPassword) async {
    try {
      await _auth.updateUser(sb.UserAttributes(password: newPassword));
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// FR04
  Future<void> logout() => _auth.signOut();

  /// Full name saved in the auth user's metadata at registration.
  String? get pendingFullName =>
      _auth.currentUser?.userMetadata?['full_name'] as String?;

  static AppUser? _toAppUser(sb.User? user) {
    if (user == null) return null;
    return AppUser(userId: user.id, email: user.email ?? '');
  }
}
