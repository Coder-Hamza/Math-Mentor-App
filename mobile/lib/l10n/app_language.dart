import 'package:flutter/widgets.dart';

/// The app's three languages. [apiValue] is the backend `language` field.
///
/// * [english]: English only.
/// * [urdu]: Urdu script, right-to-left. Maths stays in standard notation.
/// * [romanUrdu]: Urdu in Latin script mixed with English (the original style,
///   and the default). The backend calls it `urdu_english`.
enum AppLanguage {
  english('english', 'English', Locale('en')),
  urdu('urdu', 'اردو', Locale('ur')),
  romanUrdu('urdu_english', 'Roman Urdu', Locale('en'));

  const AppLanguage(this.apiValue, this.nativeName, this.locale);

  final String apiValue;

  /// The name in its own language, as shown in the language menu.
  final String nativeName;

  /// Drives Material texts and the layout direction (Urdu is RTL).
  final Locale locale;

  bool get isRtl => this == AppLanguage.urdu;

  static const AppLanguage fallback = AppLanguage.romanUrdu;

  static AppLanguage fromApi(String? value) => AppLanguage.values.firstWhere(
    (AppLanguage l) => l.apiValue == value,
    orElse: () => fallback,
  );
}
