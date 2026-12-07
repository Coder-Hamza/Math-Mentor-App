import '../l10n/app_language.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'storage_service.dart';

/// Login, registration, email codes and session lifecycle on top of [ApiService].
///
/// Accounts need a verified email: registering sends a 6-digit code, and only
/// [verifyEmail] (or a password reset) returns tokens. Each call sends the app
/// language so the email arrives in it.
class AuthService {
  AuthService(this._api, this._storage);

  final ApiService _api;
  final StorageService _storage;

  /// Seconds to wait before asking for another code when the server does not say.
  static const int defaultResendSeconds = 60;

  bool get hasToken => _storage.hasToken;

  /// Throws `emailNotVerified` (after the server emailed a code) for an
  /// account whose email was never confirmed.
  Future<User> login({
    required String email,
    required String password,
    AppLanguage language = AppLanguage.fallback,
  }) async {
    final Object? json = await _api.post('/auth/login', <String, Object?>{
      'email': email.trim(),
      'password': password,
      'language': language.apiValue,
    }, authenticated: false);
    return _signIn(json);
  }

  /// Creates the account and emails a code. Returns the seconds until a new
  /// code may be requested. No tokens yet: see [verifyEmail].
  Future<int> register({
    required String name,
    required String email,
    required String password,
    AppLanguage language = AppLanguage.fallback,
  }) async {
    final Object? json = await _api.post('/auth/register', <String, Object?>{
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'language': language.apiValue,
    }, authenticated: false);
    return _resendAfter(json);
  }

  Future<User> verifyEmail({
    required String email,
    required String code,
  }) async {
    final Object? json = await _api.post(
      '/auth/verify-email',
      <String, Object?>{'email': email.trim(), 'code': code.trim()},
      authenticated: false,
    );
    return _signIn(json);
  }

  Future<int> resendVerification({
    required String email,
    AppLanguage language = AppLanguage.fallback,
  }) async => _resendAfter(
    await _api.post('/auth/resend-verification', <String, Object?>{
      'email': email.trim(),
      'language': language.apiValue,
    }, authenticated: false),
  );

  /// Emails a reset code if the account exists (the answer never says whether
  /// it does). Returns the seconds until another code may be asked for.
  Future<int> forgotPassword({
    required String email,
    AppLanguage language = AppLanguage.fallback,
  }) async => _resendAfter(
    await _api.post('/auth/forgot-password', <String, Object?>{
      'email': email.trim(),
      'language': language.apiValue,
    }, authenticated: false),
  );

  /// Sets a new password with the emailed code and signs in.
  Future<User> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final Object? json = await _api.post(
      '/auth/reset-password',
      <String, Object?>{
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      },
      authenticated: false,
    );
    return _signIn(json);
  }

  Future<User> currentUser() => _api.getCurrentUser();

  Future<void> logout() => _storage.clearUserData();

  Future<User> _signIn(Object? json) async {
    if (json is! Map<String, dynamic>) {
      throw const ApiException(ApiErrorType.unknown);
    }
    await _storage.saveTokens(AuthTokens.fromJson(json));
    return _api.getCurrentUser();
  }

  static int _resendAfter(Object? json) {
    final Object? value = json is Map<String, dynamic>
        ? json['resend_after_seconds']
        : null;
    return value is int ? value : defaultResendSeconds;
  }
}
