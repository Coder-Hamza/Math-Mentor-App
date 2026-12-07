import '../l10n/app_language.dart';
import '../l10n/app_text.dart';

/// Everything that can go wrong talking to the backend, as the UI needs to see it.
enum ApiErrorType {
  noInternet,
  serverDown,
  timeout,
  unauthorized, // session expired (authenticated request got 401 and refresh failed)
  invalidCredentials, // 401 on login
  emailTaken, // 409 on register
  tooManyAttempts, // 429 on login: too many wrong passwords
  emailNotVerified, // 403 on login: the email was never confirmed (a code was sent)
  invalidCode, // 400: wrong, expired or used email code
  tooManyCodes, // 429: asked for codes too often (see retryAfterSeconds)
  emailUnavailable, // 503: the server could not send the email
  questionNotInChapter, // 422 from the solver: not maths, or another chapter's question
  aiUnavailable, // 503 / 502 from the tutor
  aiBusy, // 429 — free-tier quota
  notFound,
  validation,
  server,
  unknown,
}

class ApiException implements Exception {
  const ApiException(
    this.type, {
    this.statusCode,
    this.code,
    this.serverMessage,
    this.retryAfterSeconds,
    this.details,
  });

  final ApiErrorType type;
  final int? statusCode;

  /// Backend error code from the envelope, e.g. `ai_quota_exceeded`.
  final String? code;
  final String? serverMessage;

  /// The `Retry-After` header of a 429, in seconds.
  final int? retryAfterSeconds;

  /// The envelope's `details` list (e.g. the solver's suggested unit).
  final List<Map<String, dynamic>>? details;

  Map<String, dynamic>? get _firstDetail =>
      (details?.isNotEmpty ?? false) ? details!.first : null;

  /// Solver chapter check: the unit number the question belongs to, if known.
  int? get suggestedUnit => switch (_firstDetail?['suggested_unit']) {
    final int n => n,
    _ => null,
  };

  /// Solver chapter check: false when the text is not a maths question at all.
  bool get isMath => _firstDetail?['is_math'] != false;

  /// Friendly text in Roman Urdu. Screens use `AppText.of(context).apiError(e)`
  /// so the message follows the app language.
  String get userMessage => const AppText(AppLanguage.fallback).apiError(this);

  /// Whether a "Retry" button makes sense.
  bool get isRetryable => switch (type) {
    ApiErrorType.invalidCredentials ||
    ApiErrorType.emailTaken ||
    ApiErrorType.tooManyAttempts ||
    ApiErrorType.emailNotVerified ||
    ApiErrorType.invalidCode ||
    ApiErrorType.tooManyCodes ||
    ApiErrorType.questionNotInChapter ||
    ApiErrorType.validation ||
    ApiErrorType.unauthorized ||
    ApiErrorType.notFound => false,
    _ => true,
  };

  @override
  String toString() => 'ApiException($type, status: $statusCode, code: $code)';
}
