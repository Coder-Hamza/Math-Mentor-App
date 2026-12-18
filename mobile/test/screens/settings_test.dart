/// Settings tab: account, dark mode, language, clearing history, about, logout.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/constants.dart';
import 'package:mathmentor/l10n/app_language.dart';
import 'package:mathmentor/l10n/app_text.dart';
import 'package:mathmentor/screens/auth/login_screen.dart';
import 'package:mathmentor/screens/settings/settings_screen.dart';
import 'package:mathmentor/services/storage_service.dart';

import '../helpers.dart';

const AppText urdu = AppText(AppLanguage.urdu);
const AppText english = AppText(AppLanguage.english);

Finder languageTile(AppLanguage language) =>
    find.byKey(ValueKey<String>('settings-language-${language.apiValue}'));

Future<StorageService> openSettings(WidgetTester tester) async {
  usePhoneScreen(tester);
  final StorageService storage = await pumpApp(
    tester,
    FakeBackend()..withSyllabus(),
    prefs: loggedIn,
  );
  await openSettingsTab(tester);
  return storage;
}

Future<void> scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.descendant(
      of: find.byKey(const ValueKey<String>('settings-list')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Settings is the fifth tab and shows every section', (
    WidgetTester tester,
  ) async {
    await openSettings(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);

    final Finder account = find.byKey(
      const ValueKey<String>('settings-account'),
    );
    expect(
      find.descendant(of: account, matching: find.text('Sana Ahmed')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: account, matching: find.text('sana@example.com')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: account,
        matching: find.byKey(const ValueKey<String>('account-icon')),
      ),
      findsOneWidget,
    );
    for (final String heading in <String>[
      roman.appearance,
      roman.languageSection,
      roman.dataSection,
      roman.about,
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.text(roman.darkMode), findsOneWidget);
    expect(
      find.text('${roman.version(AppStrings.version)} · ${roman.tagline}'),
      findsOneWidget,
    );
    expect(find.text(roman.aboutNote), findsOneWidget);
    final Finder logout = find.byKey(const ValueKey<String>('logout-button'));
    await tester.scrollUntilVisible(
      logout,
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('settings-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(logout, findsOneWidget);
  });

  testWidgets('the current language is ticked; picking Urdu switches the app', (
    WidgetTester tester,
  ) async {
    final StorageService storage = await openSettings(tester);
    expect(
      find.descendant(
        of: languageTile(AppLanguage.romanUrdu),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );

    await tester.tap(languageTile(AppLanguage.urdu));
    await tester.pumpAndSettle();
    expect(storage.appLanguage, 'urdu');
    expect(
      find.descendant(
        of: languageTile(AppLanguage.urdu),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );
    // The bottom bar and the settings page itself are now in Urdu, right-to-left.
    expect(find.text(urdu.tabSettings), findsWidgets);
    expect(find.text(urdu.tabUnits), findsOneWidget);
    expect(find.text(urdu.appearance), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text(urdu.appearance))),
      TextDirection.rtl,
    );
    // The email stays left-to-right.
    final Text email = tester.widget<Text>(find.text('sana@example.com'));
    expect(email.textDirection, TextDirection.ltr);

    await tester.tap(languageTile(AppLanguage.english));
    await tester.pumpAndSettle();
    expect(find.text(english.appearance), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text(english.appearance))),
      TextDirection.ltr,
    );
  });

  testWidgets('clearing recent questions asks first', (
    WidgetTester tester,
  ) async {
    final StorageService storage = await openSettings(tester);
    await storage.addRecentQuestion(11, 'Mera sawal');
    final Finder clear = find.byKey(
      const ValueKey<String>('settings-clear-history'),
    );

    await scrollToAndTap(tester, clear);
    expect(find.text(roman.clearHistoryTitle), findsOneWidget);
    await tester.tap(find.text(roman.cancel));
    await tester.pumpAndSettle();
    expect(storage.recentQuestions(11), <String>['Mera sawal']);

    await scrollToAndTap(tester, clear);
    await tester.tap(
      find.byKey(const ValueKey<String>('clear-history-confirm')),
    );
    await tester.pumpAndSettle();
    expect(storage.recentQuestions(11), isEmpty);
    expect(storage.hasToken, isTrue); // still logged in
    expect(find.text(roman.historyCleared), findsOneWidget);
  });

  testWidgets(
    'logout from Settings returns to login; theme and language stay',
    (WidgetTester tester) async {
      final StorageService storage = await openSettings(tester);
      await tester.tap(languageTile(AppLanguage.english));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('settings-dark-mode')),
      );
      await tester.pumpAndSettle();

      await tapLogout(tester);
      expect(find.text(english.logoutTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('logout-confirm')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(storage.hasToken, isFalse);
      expect(storage.appLanguage, 'english');
      expect(storage.isDarkMode, isFalse);
      expect(find.text(english.loginSubtitle), findsOneWidget);
    },
  );

  testWidgets('without a loaded user there is no account card', (
    WidgetTester tester,
  ) async {
    usePhoneScreen(tester);
    await pumpApp(
      tester,
      FakeBackend(),
      prefs: loggedIn,
      home: const SettingsScreen(inTab: false),
    );
    expect(
      find.byKey(const ValueKey<String>('settings-account')),
      findsNothing,
    );
    expect(find.text(roman.settings), findsOneWidget);
  });

  test('clearRecentQuestions keeps tokens and preferences', () async {
    final StorageService storage = await makeStorage(<String, Object>{
      ...loggedIn,
      'appLanguage': 'urdu',
      'isDarkMode': false,
    });
    await storage.addRecentQuestion(3, 'q');
    await storage.clearRecentQuestions();
    expect(storage.recentQuestions(3), isEmpty);
    expect(storage.hasToken, isTrue);
    expect(storage.appLanguage, 'urdu');
    expect(storage.isDarkMode, isFalse);
  });
}
