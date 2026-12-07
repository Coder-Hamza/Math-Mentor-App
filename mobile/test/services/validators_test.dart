import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/validators.dart';
import 'package:mathmentor/l10n/app_language.dart';
import 'package:mathmentor/l10n/app_text.dart';

import '../helpers.dart';

void main() {
  group('email', () {
    test('accepts normal addresses', () {
      for (final String email in <String>[
        'sana@example.com',
        ' Sana.Ahmed+maths@gmail.com ',
        'a_b-c@mail.school.edu.pk',
      ]) {
        expect(Validators.email(email), isNull, reason: email);
      }
    });

    test('rejects broken addresses', () {
      for (final String email in <String>[
        'hamza@gmail',
        'hamza@',
        '@gmail.com',
        'hamza gmail.com',
        'hamza@@gmail.com',
        'ha mza@gmail.com',
        '.hamza@gmail.com',
        'ham..za@gmail.com',
        'hamza@-gmail.com',
        'hamza@gmail.c',
        'hamza@gmail.123',
      ]) {
        expect(Validators.email(email), roman.emailInvalid, reason: email);
      }
    });

    test('empty and too long', () {
      expect(Validators.email('  '), roman.emailRequired);
      expect(Validators.email(null), roman.emailRequired);
      expect(Validators.email('${'a' * 250}@b.co'), roman.emailTooLong);
    });
  });

  group('name', () {
    test('accepts names in any script', () {
      for (final String name in <String>[
        'Sana Ahmed',
        'M. Hamza',
        "D'Souza-Ali",
        'Muhammad  Hamza   Khan',
        'ثناء احمد',
      ]) {
        expect(Validators.name(name), isNull, reason: name);
      }
    });

    test('rejects digits, symbols and one letter', () {
      expect(Validators.name(''), roman.nameRequired);
      expect(Validators.name('A'), roman.nameTooShort);
      expect(Validators.name('A' * 101), roman.nameTooLong);
      for (final String name in <String>[
        'Sana123',
        'Sana_Ahmed',
        '<script>',
        'Sana -- Ahmed',
        '.Sana',
      ]) {
        expect(Validators.name(name), roman.nameInvalid, reason: name);
      }
    });

    test('tidyName collapses spaces like the server', () {
      expect(Validators.tidyName('  Sana \t  Ahmed '), 'Sana Ahmed');
    });
  });

  group('new password', () {
    test('rules', () {
      expect(Validators.newPassword(''), roman.passwordRequired);
      expect(Validators.newPassword('abc1'), roman.passwordTooShort(8));
      expect(Validators.newPassword('a1' * 65), roman.passwordTooLong);
      expect(Validators.newPassword(' abcdefg1'), roman.passwordEdgeSpaces);
      expect(
        Validators.newPassword('abcdefgh'),
        roman.passwordNeedsLetterAndDigit,
      );
      expect(
        Validators.newPassword('12345678'),
        roman.passwordNeedsLetterAndDigit,
      );
      expect(Validators.newPassword('maths is fun 7'), isNull);
      expect(Validators.newPassword('ریاضی12345'), isNull);
    });

    test('confirmation must match', () {
      expect(
        Validators.confirmPassword('', 'abc12345'),
        roman.confirmPasswordRequired,
      );
      expect(
        Validators.confirmPassword('abc1234', 'abc12345'),
        roman.passwordsDoNotMatch,
      );
      expect(Validators.confirmPassword('abc12345', 'abc12345'), isNull);
    });

    test('login only checks that it is not empty', () {
      expect(Validators.requiredPassword(''), roman.passwordRequired);
      expect(Validators.requiredPassword('x'), isNull);
    });
  });

  test('code is exactly 6 digits', () {
    expect(Validators.code(''), roman.codeRequired);
    expect(Validators.code('12345'), roman.codeInvalidFormat);
    expect(Validators.code('1234567'), roman.codeInvalidFormat);
    expect(Validators.code('12a456'), roman.codeInvalidFormat);
    expect(Validators.code(' 123456 '), isNull);
  });

  test('messages follow the language', () {
    const AppText english = AppText(AppLanguage.english);
    expect(Validators.name('Sana1', english), english.nameInvalid);
    expect(english.nameInvalid, startsWith('Use letters only'));
    const AppText urdu = AppText(AppLanguage.urdu);
    expect(Validators.code('1', urdu), urdu.codeInvalidFormat);
  });
}
