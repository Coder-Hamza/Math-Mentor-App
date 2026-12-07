import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/routes.dart';
import 'package:mathmentor/l10n/app_language.dart';
import 'package:mathmentor/l10n/app_text.dart';
import 'package:mathmentor/screens/auth/login_screen.dart';
import 'package:mathmentor/screens/auth/register_screen.dart';
import 'package:mathmentor/screens/auth/verify_email_screen.dart';
import 'package:mathmentor/screens/home/home_screen.dart';
import 'package:mathmentor/services/api_exception.dart';
import 'package:mathmentor/services/storage_service.dart';

import '../helpers.dart';

final Finder codeField = find.byKey(const ValueKey<String>('verify-code'));
final Finder verifyButton = find.byKey(const ValueKey<String>('verify-button'));
final Finder resendButton = find.byKey(const ValueKey<String>('resend-code'));

/// Login -> 403 email_not_verified -> the code screen.
Future<StorageService> openFromLogin(
  WidgetTester tester,
  FakeBackend backend, {
  Map<String, Object> prefs = const <String, Object>{},
}) async {
  usePhoneScreen(tester);
  backend.onError('POST', '/auth/login', 403, 'email_not_verified');
  final StorageService storage = await pumpApp(tester, backend, prefs: prefs);
  await tester.enterText(
    find.byKey(const ValueKey<String>('login-email')),
    ' sana@example.com ',
  );
  await tester.enterText(
    find.byKey(const ValueKey<String>('login-password')),
    'secret123',
  );
  await tester.tap(find.byKey(const ValueKey<String>('login-button')));
  await tester.pumpAndSettle();
  return storage;
}

bool resendEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(resendButton).onPressed != null;

void main() {
  testWidgets('an unverified login opens the code screen, then home', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..withSyllabus()
      ..on('POST', '/auth/verify-email', tokens());
    final StorageService storage = await openFromLogin(tester, backend);

    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.textContaining('sana@example.com'), findsOneWidget);
    // The 403 message is not left on the screen: the code screen explains.
    expect(find.byKey(const ValueKey<String>('form-error')), findsNothing);

    await tester.enterText(codeField, '654321');
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(storage.accessToken, 'verified-access');
  });

  testWidgets('a wrong code shows an error and stays', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..onError('POST', '/auth/verify-email', 400, 'invalid_code');
    await openFromLogin(tester, backend);
    await tester.enterText(codeField, '000000');
    await tester.pumpAndSettle();
    expect(
      find.text(roman.apiError(const ApiException(ApiErrorType.invalidCode))),
      findsOneWidget,
    );
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
  });

  testWidgets('the code must have 6 digits; letters cannot be typed', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend();
    await openFromLogin(tester, backend);
    await tester.enterText(codeField, '12a4');
    await tester.tap(verifyButton);
    await tester.pump();
    expect(find.text(roman.codeInvalidFormat), findsOneWidget);
    expect(backend.calls('POST', '/auth/verify-email'), isEmpty);

    await tester.enterText(codeField, '');
    await tester.tap(verifyButton);
    await tester.pump();
    expect(find.text(roman.codeRequired), findsOneWidget);
  });

  testWidgets('resend waits for the countdown, then sends a new code', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on('POST', '/auth/resend-verification', <String, Object?>{
        'message': 'sent',
        'resend_after_seconds': 60,
      }, status: 202);
    await openFromLogin(tester, backend);

    // The countdown is running (the screen opened a moment ago).
    expect(resendEnabled(tester), isFalse);
    expect(find.textContaining('second mein'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(resendEnabled(tester), isTrue);
    expect(find.text(roman.resendCode), findsOneWidget);

    await tester.tap(resendButton);
    await tester.pumpAndSettle();
    expect(find.text(roman.codeSent), findsOneWidget);
    expect(resendEnabled(tester), isFalse);
    expect(
      jsonDecode(
        backend.calls('POST', '/auth/resend-verification').single.body,
      ),
      <String, Object?>{
        'email': 'sana@example.com',
        'language': 'urdu_english',
      },
    );
  });

  testWidgets('too many codes: the wait from Retry-After is shown', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..handle(
        'POST',
        '/auth/resend-verification',
        (_) async => tooManyCodes(1500),
      );
    await openFromLogin(tester, backend);
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(resendButton);
    await tester.pumpAndSettle();
    expect(find.text('Naya code 25 minute baad mangwayein.'), findsOneWidget);
    expect(find.textContaining('second mein'), findsOneWidget);
    expect(resendEnabled(tester), isFalse);
  });

  testWidgets('email sending failure is explained', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..onError('POST', '/auth/resend-verification', 503, 'email_unavailable');
    await openFromLogin(tester, backend);
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(resendButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Email nahi bheji ja saki'), findsOneWidget);
    expect(resendEnabled(tester), isTrue);
  });

  testWidgets('"use another email" goes back to the form', (
    WidgetTester tester,
  ) async {
    await openFromLogin(tester, FakeBackend());
    await tester.tap(find.byKey(const ValueKey<String>('use-another-email')));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('opened directly it offers the register screen', (
    WidgetTester tester,
  ) async {
    usePhoneScreen(tester);
    await pumpApp(
      tester,
      FakeBackend(),
      home: const VerifyEmailScreen(email: 'sana@example.com'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('use-another-email')));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('the route builds the screen with its countdown', (
    WidgetTester tester,
  ) async {
    usePhoneScreen(tester);
    await pumpApp(tester, FakeBackend());
    final NavigatorState nav = tester.state(find.byType(Navigator).first);
    nav.pushNamed(
      Routes.verifyEmail,
      arguments: const VerifyEmailRouteArgs(
        email: 'a@b.co',
        resendAfterSeconds: 5,
      ),
    );
    await tester.pumpAndSettle();
    final VerifyEmailScreen screen = tester.widget(
      find.byType(VerifyEmailScreen),
    );
    expect(screen.email, 'a@b.co');
    expect(screen.resendAfterSeconds, 5);
    expect(resendEnabled(tester), isFalse);
  });

  testWidgets('in Urdu the email is sent in Urdu and the screen is RTL', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend();
    await openFromLogin(
      tester,
      backend,
      prefs: const <String, Object>{'appLanguage': 'urdu'},
    );
    const AppText urdu = AppText(AppLanguage.urdu);
    expect(find.text(urdu.verifyTitle), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(VerifyEmailScreen))),
      TextDirection.rtl,
    );
    expect(
      jsonDecode(backend.calls('POST', '/auth/login').single.body)['language'],
      'urdu',
    );
  });
}
