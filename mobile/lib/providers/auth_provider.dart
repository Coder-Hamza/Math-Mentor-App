import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._auth, ApiService api) {
    api.onUnauthorized = _onSessionExpired;
  }

  final AuthService _auth;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  bool _busy = false;
  ApiException? _error;
  bool _sessionExpired = false;

  AuthStatus get status => _status;
  User? get user => _user;
  bool get isBusy => _busy;

  /// The last login/register failure; screens show it in the app language.
  ApiException? get error => _error;

  /// True once after a 401 forced a logout, so the login screen can explain why.
  bool get sessionExpired => _sessionExpired;

  /// Splash: decide where to go. A stored token is checked with /auth/me.
  Future<void> bootstrap() async {
    if (!_auth.hasToken) {
      _set(AuthStatus.unauthenticated);
      return;
    }
    try {
      _user = await _auth.currentUser();
      _set(AuthStatus.authenticated);
    } on ApiException catch (e) {
      // Offline or server down: keep the session; screens show retry buttons.
      _set(
        e.type == ApiErrorType.unauthorized
            ? AuthStatus.unauthenticated
            : AuthStatus.authenticated,
      );
    }
  }

  /// False on failure; `error.type == emailNotVerified` means a code was
  /// emailed and the verify screen should open.
  Future<bool> login(
    String email,
    String password, [
    AppLanguage language = AppLanguage.fallback,
  ]) => _signIn(
    () => _auth.login(email: email, password: password, language: language),
  );

  /// Creates the account and emails a code. Returns the seconds until a new
  /// code may be asked for, or null on failure (see [error]).
  Future<int?> register(
    String name,
    String email,
    String password, [
    AppLanguage language = AppLanguage.fallback,
  ]) => _run(
    () => _auth.register(
      name: name,
      email: email,
      password: password,
      language: language,
    ),
  );

  Future<bool> verifyEmail(String email, String code) =>
      _signIn(() => _auth.verifyEmail(email: email, code: code));

  /// Seconds until the next resend, or null on failure (see [error]).
  Future<int?> resendVerification(
    String email, [
    AppLanguage language = AppLanguage.fallback,
  ]) => _run(() => _auth.resendVerification(email: email, language: language));

  /// Seconds until the next code, or null on failure (see [error]).
  Future<int?> forgotPassword(
    String email, [
    AppLanguage language = AppLanguage.fallback,
  ]) => _run(() => _auth.forgotPassword(email: email, language: language));

  Future<bool> resetPassword(String email, String code, String newPassword) =>
      _signIn(
        () => _auth.resetPassword(
          email: email,
          code: code,
          newPassword: newPassword,
        ),
      );

  Future<void> logout() async {
    await _auth.logout();
    _user = null;
    _set(AuthStatus.unauthenticated);
  }

  void clearError() {
    if (_error != null || _sessionExpired) {
      _error = null;
      _sessionExpired = false;
      notifyListeners();
    }
  }

  Future<bool> _signIn(Future<User> Function() action) async {
    final User? user = await _run(action);
    if (user == null) {
      return false;
    }
    _user = user;
    _set(AuthStatus.authenticated);
    return true;
  }

  /// Runs [action] with the busy flag; failures land in [error] and give null.
  Future<T?> _run<T extends Object>(Future<T> Function() action) async {
    _busy = true;
    _error = null;
    _sessionExpired = false;
    notifyListeners();
    try {
      return await action();
    } on ApiException catch (e) {
      _error = e;
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _onSessionExpired() {
    _user = null;
    _sessionExpired = true;
    _set(AuthStatus.unauthenticated);
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
