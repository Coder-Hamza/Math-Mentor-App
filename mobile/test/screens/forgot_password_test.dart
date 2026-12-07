import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/screens/auth/forgot_password_screen.dart';
import 'package:mathmentor/screens/auth/login_screen.dart';
import 'package:mathmentor/screens/home/home_screen.dart';
import 'package:mathmentor/services/storage_service.dart';

import '../helpers.dart';

final Finder forgotEmail = find.byKey(const ValueKey<String>('forgot-email'));
final Finder sendCode = find.byKey(const ValueKey<String>('send-code-button'));
final Finder resetCode = find.byKey(const ValueKey<String>('reset-code'));
final Finder resetPassword = find.byKey(
  const ValueKey<String>('reset-password'),
);
final Finder resetConfirm = find.byKey(const ValueKey<String>('reset-confirm'));
final Finder saveButton = find.byKey(
  const ValueKey<String>('save-password-button'),
);
final Finder resendButton = find.byKey(const ValueKey<String>('reset-resend'));

const Map<String, Object?> codeSent = <String, Object?>{
  'message': 'sent',
  'resend_after_seconds': 60,
};

bool resendEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(resendButton).onPressed != null;

/// Login (with [email] typed) -> "Password bhool gaye?".
Future<StorageService> openForgot(
  WidgetTester tester,
  FakeBackend backend, {
  String email = '',
}) async {
  usePhoneScreen(tester);
  final StorageService storage = await pumpApp(tester, backend);
  await tester.enterText(
    find.byKey(const ValueKey<String>('login-email')),
    email,
  );
  await tester.tap(find.byKey(const ValueKey<String>('forgot-password')));
  await tester.pumpAndSettle();
  return storage;
}

Future<void> fillReset(
  WidgetTester tester, {
  String code = '123456',
  String password = 'naya-password-9',
  String? confirm,
}) async {
  await tester.enterText(resetCode, code);
  await tester.enterText(resetPassword, password);
  await tester.enterText(resetConfirm, confirm ?? password);
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('full reset: email -> code + new password -> home', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..withSyllabus()
      ..on('POST', '/auth/forgot-password', codeSent, status: 202)
      ..on('POST', '/auth/reset-password', tokens());
    final StorageService storage = await openForgot(
      tester,
      backend,
      email: 'sana@example.com',
    );

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text(roman.forgotSubtitle), findsOneWidget);
    // The email typed on the login screen is carried over.
    expect(find.text('sana@example.com'), findsOneWidget);

    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    expect(find.text(roman.resetSubtitle('sana@example.com')), findsOneWidget);
    expect(
      jsonDecode(backend.calls('POST', '/auth/forgot-password').single.body),
      <String, Object?>{
        'email': 'sana@example.com',
        'language': 'urdu_english',
      },
    );

    await fillReset(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(storage.accessToken, 'verified-access');
    expect(
      jsonDecode(backend.calls('POST', '/auth/reset-password').single.body),
      <String, Object?>{
        'email': 'sana@example.com',
        'code': '123456',
        'new_password': 'naya-password-9',
      },
    );
  });

  testWidgets('a bad email is caught before sending', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend();
    await openForgot(tester, backend);
    await tester.tap(sendCode);
    await tester.pump();
    expect(find.text(roman.emailRequired), findsOneWidget);
    await tester.enterText(forgotEmail, 'hamza@gmail');
    await tester.tap(sendCode);
    await tester.pump();
    expect(find.text(roman.emailInvalid), findsOneWidget);
    expect(backend.requests, isEmpty);
  });

  testWidgets('new password rules and confirmation are checked', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on('POST', '/auth/forgot-password', codeSent, status: 202);
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();

    await fillReset(tester, code: '12', password: 'password', confirm: 'x');
    expect(find.text(roman.codeInvalidFormat), findsOneWidget);
    expect(find.text(roman.passwordNeedsLetterAndDigit), findsOneWidget);
    expect(find.text(roman.passwordsDoNotMatch), findsOneWidget);
    expect(backend.calls('POST', '/auth/reset-password'), isEmpty);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('a wrong code shows the error and keeps the form', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on('POST', '/auth/forgot-password', codeSent, status: 202)
      ..onError('POST', '/auth/reset-password', 400, 'invalid_code');
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    await fillReset(tester);
    expect(find.textContaining('Code ghalat hai'), findsOneWidget);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('resend after the countdown; change email goes back', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on('POST', '/auth/forgot-password', codeSent, status: 202);
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();

    expect(resendEnabled(tester), isFalse);
    await tester.pump(const Duration(seconds: 60));
    expect(resendEnabled(tester), isTrue);
    await tester.tap(resendButton);
    await tester.pumpAndSettle();
    expect(find.text(roman.codeSent), findsOneWidget);
    expect(backend.calls('POST', '/auth/forgot-password'), hasLength(2));

    await tester.tap(find.byKey(const ValueKey<String>('reset-change-email')));
    await tester.pumpAndSettle();
    expect(forgotEmail, findsOneWidget);
    expect(find.text('sana@example.com'), findsOneWidget);
  });

  testWidgets('too many codes: wait shown, countdown started', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..on('POST', '/auth/forgot-password', codeSent, status: 202);
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    backend.handle(
      'POST',
      '/auth/forgot-password',
      (_) async => tooManyCodes(120),
    );
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(resendButton);
    await tester.pumpAndSettle();
    expect(find.text('Naya code 2 minute baad mangwayein.'), findsOneWidget);
    expect(resendEnabled(tester), isFalse);
  });

  testWidgets('email sending failure on the first step', (
    WidgetTester tester,
  ) async {
    final FakeBackend backend = FakeBackend()
      ..onError('POST', '/auth/forgot-password', 503, 'email_unavailable');
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    expect(find.textContaining('Email nahi bheji ja saki'), findsOneWidget);
    expect(sendCode, findsOneWidget);
  });

  testWidgets('back to login clears the error', (WidgetTester tester) async {
    final FakeBackend backend = FakeBackend()
      ..onError('POST', '/auth/forgot-password', 503, 'email_unavailable');
    await openForgot(tester, backend, email: 'sana@example.com');
    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('form-error')), findsNothing);
  });
}
