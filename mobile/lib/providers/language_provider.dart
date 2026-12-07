import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../l10n/app_text.dart';
import '../services/storage_service.dart';

/// The app language (English / Urdu / Roman Urdu), saved in SharedPreferences under
/// `appLanguage`. Like the theme it is a device preference: it survives logout.
///
/// It sets the language of the whole UI and of the AI answers (tutor, solver,
/// practice messages).
class LanguageProvider extends ChangeNotifier {
  LanguageProvider(this._storage)
    : _language = AppLanguage.fromApi(_storage.appLanguage);

  final StorageService _storage;
  AppLanguage _language;

  AppLanguage get language => _language;
  AppText get text => AppText(_language);

  Future<void> setLanguage(AppLanguage value) async {
    if (value == _language) {
      return;
    }
    _language = value;
    notifyListeners();
    await _storage.saveAppLanguage(value.apiValue);
  }
}
