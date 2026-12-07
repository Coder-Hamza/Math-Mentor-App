import '../l10n/app_language.dart';
import '../l10n/app_text.dart';
import 'constants.dart';

/// Form validators. They mirror the backend rules (app/schemas/user.py) so a
/// form the phone accepts is never rejected by the server. Messages come from
/// [AppText]; without one they are in Roman Urdu.
class Validators {
  Validators._();

  static const AppText _fallback = AppText(AppLanguage.fallback);

  static const int maxEmailLength = 254;
  static const int maxPasswordLength = 128;
  static const int maxNameLength = 100;

  // local@domain.tld — letters, digits and the usual symbols before the @;
  // domain labels of letters/digits/hyphens; a top-level domain of 2+ letters.
  static final RegExp _email = RegExp(
    r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*"
    r'@(?:[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,}$',
  );

  // Letters of any script (Urdu names too), joined by a space, dot, apostrophe
  // or hyphen; an optional dot at the end ("M. Hamza", "D'Souza-Ali").
  static final RegExp _name = RegExp(
    r"^\p{L}+(?:[ .'\-]{1,2}\p{L}+)*\.?$",
    unicode: true,
  );
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _code = RegExp(r'^[0-9]{6}$');

  /// Collapses runs of whitespace, as the server does before saving a name.
  static String tidyName(String value) =>
      value.trim().split(RegExp(r'\s+')).join(' ');

  static String? email(String? value, [AppText t = _fallback]) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) {
      return t.emailRequired;
    }
    if (v.length > maxEmailLength) {
      return t.emailTooLong;
    }
    if (!_email.hasMatch(v)) {
      return t.emailInvalid;
    }
    return null;
  }

  /// Login: only "not empty" — the server decides if it is correct.
  static String? requiredPassword(String? value, [AppText t = _fallback]) =>
      (value ?? '').isEmpty ? t.passwordRequired : null;

  /// A password chosen now (register, reset): 8–128 characters, at least one
  /// letter and one number, no space at the start or end.
  static String? newPassword(String? value, [AppText t = _fallback]) {
    final String v = value ?? '';
    if (v.isEmpty) {
      return t.passwordRequired;
    }
    if (v.length < ApiConfig.minPasswordLength) {
      return t.passwordTooShort(ApiConfig.minPasswordLength);
    }
    if (v.length > maxPasswordLength) {
      return t.passwordTooLong;
    }
    if (v != v.trim()) {
      return t.passwordEdgeSpaces;
    }
    if (!hasLetter(v) || !hasDigit(v)) {
      return t.passwordNeedsLetterAndDigit;
    }
    return null;
  }

  static bool hasLetter(String value) => _letter.hasMatch(value);
  static bool hasDigit(String value) => _digit.hasMatch(value);

  /// "Confirm password" must repeat [password] exactly.
  static String? confirmPassword(
    String? value,
    String password, [
    AppText t = _fallback,
  ]) {
    if ((value ?? '').isEmpty) {
      return t.confirmPasswordRequired;
    }
    return value == password ? null : t.passwordsDoNotMatch;
  }

  static String? name(String? value, [AppText t = _fallback]) {
    final String v = tidyName(value ?? '');
    if (v.isEmpty) {
      return t.nameRequired;
    }
    if (v.length < 2) {
      return t.nameTooShort;
    }
    if (v.length > maxNameLength) {
      return t.nameTooLong;
    }
    if (!_name.hasMatch(v)) {
      return t.nameInvalid;
    }
    return null;
  }

  /// The 6-digit code from the email.
  static String? code(String? value, [AppText t = _fallback]) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) {
      return t.codeRequired;
    }
    return _code.hasMatch(v) ? null : t.codeInvalidFormat;
  }
}
