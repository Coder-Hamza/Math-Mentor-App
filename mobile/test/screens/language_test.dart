/// App language: English / Urdu (RTL) / Roman Urdu for the whole UI and the AI
/// answers; saved on the device and kept on logout.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/validators.dart';
import 'package:mathmentor/l10n/app_language.dart';
import 'package:mathmentor/l10n/app_text.dart';
import 'package:mathmentor/models/topic.dart';
import 'package:mathmentor/models/unit.dart';
import 'package:mathmentor/providers/language_provider.dart';
import 'package:mathmentor/screens/home/home_screen.dart';
import 'package:mathmentor/screens/practice/practice_screen.dart';
import 'package:mathmentor/screens/solver/solver_screen.dart';
import 'package:mathmentor/screens/tutor/tutor_screen.dart';
import 'package:mathmentor/services/api_exception.dart';
import 'package:mathmentor/services/storage_service.dart';

import '../helpers.dart';

final Finder menu = find.byKey(const ValueKey<String>('language-menu'));

const AppText english = AppText(AppLanguage.english);
const AppText urdu = AppText(AppLanguage.urdu);

Map<String, Object> withLanguage(AppLanguage language) => <String, Object>{
  ...loggedIn,
  'appLanguage': language.apiValue,
};

Future<void> chooseLanguage(WidgetTester tester, AppLanguage language) async {
  await tester.tap(menu.first);
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(ValueKey<String>('language-${language.apiValue}')).last,
  );
  await tester.pumpAndSettle();
}

TextDirection directionOf(WidgetTester tester, Finder finder) =>
    Directionality.of(tester.element(finder));

Map<String, dynamic> lastBody(FakeBackend backend, String path) =>
    jsonDecode(backend.calls('POST', path).last.body) as Map<String, dynamic>;

void main() {
  group('AppLanguage', () {
    test('API values match the backend', () {
      expect(AppLanguage.values.map((AppLanguage l) => l.apiValue), <String>[
        'english',
        'urdu',
        'urdu_english',
      ]);
    });

    test('fromApi falls back to Roman Urdu', () {
      expect(AppLanguage.fromApi('urdu'), AppLanguage.urdu);
      expect(AppLanguage.fromApi(null), AppLanguage.romanUrdu);
      expect(AppLanguage.fromApi('french'), AppLanguage.romanUrdu);
    });

    test('only Urdu is right-to-left', () {
      expect(
        AppLanguage.values.where((AppLanguage l) => l.isRtl),
        <AppLanguage>[AppLanguage.urdu],
      );
      expect(AppLanguage.urdu.locale, const Locale('ur'));
    });
  });

  group('AppText', () {
    test('the three languages differ', () {
      expect(english.tabPractice, 'Practice');
      expect(urdu.tabPractice, 'مشق');
      expect(roman.retry, 'Dobara try karein');
      expect(english.retry, 'Try again');
      expect(urdu.retry, 'دوبارہ کوشش کریں');
    });

    test('every error type has a message in every language', () {
      for (final AppLanguage language in AppLanguage.values) {
        final AppText t = AppText(language);
        for (final ApiErrorType type in ApiErrorType.values) {
          expect(t.apiError(ApiException(type)), isNotEmpty);
        }
      }
      expect(
        english.apiError(
          const ApiException(ApiErrorType.validation, serverMessage: 'Bad id'),
        ),
        'Invalid input. Bad id',
      );
      expect(
        urdu.apiError(const ApiException(ApiErrorType.validation)),
        'معلومات درست نہیں۔',
      );
      expect(
        english.apiError(const ApiException(ApiErrorType.unauthorized)),
        english.sessionExpired,
      );
    });

    test('difficulty, units and counts', () {
      expect(urdu.difficulty(Difficulty.hard), 'مشکل');
      expect(english.difficulty(Difficulty.easy), 'Easy');
      expect(roman.difficulty(Difficulty.medium), 'Medium');
      expect(urdu.unitWithTitle(3, 'Vectors'), 'یونٹ 3: Vectors');
      expect(english.practiceUnit(6), 'Practice: Unit 6');
      expect(english.greeting(null), 'Hello!');
      expect(urdu.greeting('Sana'), 'السلام علیکم، Sana!');
      expect(english.percentCorrect(1, 4), '1/4 correct');
    });

    test('validators speak the chosen language', () {
      expect(Validators.email('', english), 'Email is required');
      expect(Validators.email('x', urdu), 'درست ای میل لکھیں');
      expect(Validators.requiredPassword('', english), 'Password is required');
      expect(
        Validators.newPassword('short', english),
        'Password must be at least 8 characters',
      );
      expect(Validators.name('', urdu), 'نام ضروری ہے');
    });

    testWidgets('without a scope it falls back to Roman Urdu', (
      WidgetTester tester,
    ) async {
      late AppText text;
      await tester.pumpWidget(
        Builder(
          builder: (BuildContext context) {
            text = AppText.of(context);
            return const SizedBox();
          },
        ),
      );
      expect(text.language, AppLanguage.romanUrdu);
    });
  });

  group('LanguageProvider', () {
    test('defaults to Roman Urdu and saves the choice', () async {
      final StorageService storage = await makeStorage();
      final LanguageProvider provider = LanguageProvider(storage);
      expect(provider.language, AppLanguage.romanUrdu);

      int notified = 0;
      provider.addListener(() => notified++);
      await provider.setLanguage(AppLanguage.urdu);
      await provider.setLanguage(AppLanguage.urdu); // no change, no notify
      expect(notified, 1);
      expect(provider.text.language, AppLanguage.urdu);
      expect(storage.appLanguage, 'urdu');
      expect(LanguageProvider(storage).language, AppLanguage.urdu);
    });

    test('the language survives logout', () async {
      final StorageService storage = await makeStorage(<String, Object>{
        ...loggedIn,
        'appLanguage': 'english',
      });
      await storage.clearUserData();
      expect(storage.appLanguage, 'english');
    });
  });

  group('switching the language', () {
    testWidgets(
      'the menu lists the three languages and ticks the current one',
      (WidgetTester tester) async {
        await pumpApp(tester, FakeBackend());
        await tester.tap(menu);
        await tester.pumpAndSettle();
        expect(find.text('English'), findsOneWidget);
        expect(find.text('اردو'), findsOneWidget);
        expect(find.text('Roman Urdu'), findsOneWidget);
        final CheckedPopupMenuItem<AppLanguage> current = tester
            .widget<CheckedPopupMenuItem<AppLanguage>>(
              find.byKey(const ValueKey<String>('language-urdu_english')),
            );
        expect(current.checked, isTrue);
      },
    );

    testWidgets('Urdu turns the login screen right-to-left and is saved', (
      WidgetTester tester,
    ) async {
      final StorageService storage = await pumpApp(tester, FakeBackend());
      expect(find.text(roman.loginSubtitle), findsOneWidget);
      expect(
        directionOf(tester, find.text(roman.loginSubtitle)),
        TextDirection.ltr,
      );

      await chooseLanguage(tester, AppLanguage.urdu);
      expect(find.text(urdu.loginSubtitle), findsOneWidget);
      expect(find.text(roman.loginSubtitle), findsNothing);
      expect(
        directionOf(tester, find.text(urdu.loginSubtitle)),
        TextDirection.rtl,
      );
      expect(storage.appLanguage, 'urdu');

      await chooseLanguage(tester, AppLanguage.english);
      expect(find.text(english.loginSubtitle), findsOneWidget);
      expect(
        directionOf(tester, find.text(english.loginSubtitle)),
        TextDirection.ltr,
      );
    });

    testWidgets('a saved language is used from the first frame', (
      WidgetTester tester,
    ) async {
      usePhoneScreen(tester);
      await pumpApp(
        tester,
        FakeBackend()..withSyllabus(),
        prefs: withLanguage(AppLanguage.english),
        home: const HomeScreen(),
      );
      for (final String label in <String>[
        'Units',
        'Solver',
        'Practice',
        'Progress',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text(english.whichUnit), findsOneWidget);
      expect(find.text(english.greeting(null)), findsOneWidget);
    });

    testWidgets('form errors follow the language', (WidgetTester tester) async {
      await pumpApp(
        tester,
        FakeBackend(),
        prefs: <String, Object>{'appLanguage': 'urdu'},
      );
      await tester.tap(find.byKey(const ValueKey<String>('login-button')));
      await tester.pumpAndSettle();
      expect(find.text('ای میل ضروری ہے'), findsOneWidget);
      expect(find.text('پاس ورڈ ضروری ہے'), findsOneWidget);
    });

    testWidgets('a login failure is shown in the current language', (
      WidgetTester tester,
    ) async {
      final FakeBackend backend = FakeBackend()
        ..onError('POST', '/auth/login', 401, 'invalid_credentials');
      await pumpApp(tester, backend);
      await tester.enterText(
        find.byKey(const ValueKey<String>('login-email')),
        'sana@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('login-password')),
        'wrong-password',
      );
      await tester.tap(find.byKey(const ValueKey<String>('login-button')));
      await tester.pumpAndSettle();
      const ApiException error = ApiException(ApiErrorType.invalidCredentials);
      expect(find.text(roman.apiError(error)), findsOneWidget);

      // The stored error is re-worded when the language changes.
      await chooseLanguage(tester, AppLanguage.english);
      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });
  });

  group('AI answers use the app language', () {
    testWidgets('the tutor asks in Urdu', (WidgetTester tester) async {
      final FakeBackend backend = FakeBackend()
        ..on('POST', '/tutor/ask', tutorJson());
      await pumpApp(
        tester,
        backend,
        prefs: withLanguage(AppLanguage.urdu),
        home: TutorScreen(
          topic: Topic.fromJson(topicsJson.first),
          unit: Unit.fromJson(unitsJson.first),
        ),
      );
      expect(find.text(urdu.aiTutor), findsOneWidget);
      expect(find.textContaining('· اردو'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('tutor-input')),
        'Q',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('send-button')));
      await tester.pumpAndSettle();
      expect(lastBody(backend, '/tutor/ask')['language'], 'urdu');
      expect(find.text(urdu.sympyVerified), findsOneWidget);
    });

    testWidgets('practice sends the language with the answer', (
      WidgetTester tester,
    ) async {
      usePhoneScreen(tester);
      final FakeBackend backend = FakeBackend()
        ..on('GET', '/practice/random', practiceQuestionsJson)
        ..on('POST', '/practice/submit', practiceResultJson());
      await pumpApp(
        tester,
        backend,
        prefs: withLanguage(AppLanguage.english),
        home: const PracticeScreen(unitNumber: 2),
      );
      expect(find.text('Practice: Unit 2'), findsOneWidget);
      expect(find.text('Question 1/3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('option-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('submit-answer')));
      await tester.pumpAndSettle();
      expect(lastBody(backend, '/practice/submit')['language'], 'english');
      expect(find.text('Correct answer!'), findsOneWidget);
    });

    testWidgets('the solver solves in Urdu, maths stays left-to-right', (
      WidgetTester tester,
    ) async {
      usePhoneScreen(tester);
      final FakeBackend backend = FakeBackend()
        ..withSyllabus()
        ..on('POST', '/solver/solve', <String, Object?>{
          'question': 'Solve x^2 - 5x + 6 = 0',
          'chapter': 'Complex Numbers',
          'solution': 'Question: ...',
          'steps': <Object?>[
            <String, Object?>{
              'step_number': 1,
              'title': 'Factorise',
              'explanation': 'Split the middle term.',
              'formula_used': null,
              'calculation': '(x - 2)(x - 3) = 0',
            },
          ],
          'method_used': 'Factorisation',
          'formulas_applied': <String>[],
          'key_concepts': <String>[],
          'answer_verified': false,
          'book_answer': null,
          'our_answer': 'x = 2, x = 3',
          'sympy_verified': true,
          'difficulty_level': 'easy',
          'pro_tip': 'Check by substituting.',
          'exam_answer': 'Q. Solve\nAns: x = 2, 3',
          'warning': null,
        });
      await pumpApp(
        tester,
        backend,
        prefs: withLanguage(AppLanguage.urdu),
        home: const SolverScreen(),
      );
      expect(find.text(urdu.solverTitle), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('solver-chapter')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(urdu.unitWithTitle(1, 'Complex Numbers')).last,
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('solver-question')),
        'Solve x^2 - 5x + 6 = 0',
      );
      await tester.tap(find.byKey(const ValueKey<String>('solve-button')));
      await tester.pumpAndSettle();

      expect(lastBody(backend, '/solver/solve')['language'], 'urdu');
      expect(find.text('پہلا قدم'), findsOneWidget);
      final SelectableText answer = tester.widget<SelectableText>(
        find.byKey(const ValueKey<String>('solver-our-answer')),
      );
      expect(answer.textDirection, TextDirection.ltr);
    });
  });
}
