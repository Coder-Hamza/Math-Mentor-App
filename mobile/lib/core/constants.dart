/// Where the FastAPI backend lives. Chosen at build time, no code change needed:
///
/// * Android emulator (default): `flutter run` -> `http://10.0.2.2:8000`
///   (10.0.2.2 is the host PC as seen from the emulator).
/// * Phone over USB: `adb reverse tcp:8000 tcp:8000`, then
///   `flutter run --dart-define=API_TARGET=usb` -> `http://127.0.0.1:8000`.
/// * Anything else (phone on Wi-Fi, a deployed server):
///   `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000`
///   (start the backend with `--host 0.0.0.0` so the phone can reach it).
///   API_BASE_URL wins over API_TARGET.
class ApiConfig {
  ApiConfig._();

  static const String emulatorBaseUrl = 'http://10.0.2.2:8000';
  static const String usbBaseUrl = 'http://127.0.0.1:8000';

  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const String _target = String.fromEnvironment(
    'API_TARGET',
    defaultValue: 'emulator',
  );
  static const String baseUrl = _baseUrlOverride != ''
      ? _baseUrlOverride
      : _target == 'usb'
      ? usbBaseUrl
      : emulatorBaseUrl;

  /// Same rule as [baseUrl], callable with any values (used by tests).
  static String resolveBaseUrl({String override = '', String target = ''}) {
    if (override.isNotEmpty) {
      return override;
    }
    return target == 'usb' ? usbBaseUrl : emulatorBaseUrl;
  }

  static const String apiPrefix = '/api/v1';

  /// Normal requests give up (and show "Dobara try karein") after 30 s.
  static const Duration requestTimeout = Duration(seconds: 30);

  /// The backend caps the tutor at 30 s; allow a little extra for the network.
  static const Duration tutorTimeout = Duration(seconds: 40);

  /// The solver endpoint: 8 s chapter check + 45 s solve (~53 s); plus network slack.
  static const Duration solverTimeout = Duration(seconds: 65);

  static const int maxQuestionLength = 500;
  static const int maxSolverQuestionLength = 1000;
  static const int maxSolverBookAnswerLength = 500;
  static const int minPasswordLength = 8;
}

class AppStrings {
  AppStrings._();

  /// The brand name is never translated. Every other text lives in `AppText`
  /// (lib/l10n/app_text.dart), in English, Urdu and Roman Urdu.
  static const String appName = 'MathMentor AI';

  /// Shown in Settings; keep in step with `version:` in pubspec.yaml.
  static const String version = '1.0.0';
}
