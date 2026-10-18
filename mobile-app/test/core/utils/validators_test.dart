import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/utils/validators.dart';

void main() {
  group('identifier', () {
    test('accepts usernames and emails', () {
      expect(Validators.identifier('john_doe'), isNull);
      expect(Validators.identifier('john.doe-1'), isNull);
      expect(Validators.identifier('john@example.com'), isNull);
      expect(Validators.identifier('தமிழ்'), isNull);
    });

    test('rejects empty and invalid values', () {
      expect(Validators.identifier(''), isNotNull);
      expect(Validators.identifier('   '), isNotNull);
      expect(Validators.identifier('john doe'), isNotNull);
      expect(Validators.identifier('john@'), isNotNull);
    });
  });

  group('username (register)', () {
    test('valid', () {
      expect(Validators.username('abc'), isNull);
      expect(Validators.username('user_123'), isNull);
      expect(Validators.username('a' * 20), isNull);
    });

    test('length bounds 3–20', () {
      expect(Validators.username('ab'), contains('at least 3'));
      expect(Validators.username('a' * 21), contains('not exceed 20'));
    });

    test('only letters, numbers, underscores', () {
      expect(Validators.username('john.doe'), isNotNull);
      expect(Validators.username('john-doe'), isNotNull);
      expect(Validators.username('john doe'), isNotNull);
    });
  });

  group('displayName', () {
    test('valid', () {
      expect(Validators.displayName('John Doe'), isNull);
      expect(Validators.displayName("O'Neil-Smith"), isNull);
      expect(Validators.displayName('முருகன்'), isNull);
    });

    test('invalid', () {
      expect(Validators.displayName('Jo'), isNotNull);
      expect(Validators.displayName('1John'), isNotNull);
      expect(Validators.displayName('John2'), isNotNull);
      expect(Validators.displayName('a' * 51), isNotNull);
    });
  });

  group('strongPassword (mirrors backend RegisterDto)', () {
    test('accepts a password meeting every rule', () {
      expect(Validators.strongPassword('Abcdef1!'), isNull);
    });

    test('reports each missing rule', () {
      expect(Validators.strongPassword(''), contains('required'));
      expect(Validators.strongPassword('Ab1!'), contains('at least 8'));
      expect(Validators.strongPassword('Abcdef1!${'x' * 60}'), contains('not exceed 64'));
      expect(Validators.strongPassword('abcdef1!'), contains('uppercase'));
      expect(Validators.strongPassword('ABCDEF1!'), contains('lowercase'));
      expect(Validators.strongPassword('Abcdefg!'), contains('number'));
      expect(Validators.strongPassword('Abcdefg1'), contains('special'));
    });

    test('a Tamil letter satisfies both upper- and lower-case rules', () {
      expect(Validators.strongPassword('தமிழ்123!'), isNull);
    });

    test('checklist mirrors the validator', () {
      final rules = Validators.passwordRules('abc');
      expect(rules.where((r) => r.satisfied).map((r) => r.label), ['A lowercase letter']);
      expect(Validators.passwordRules('Abcdef1!').every((r) => r.satisfied), isTrue);
    });
  });

  test('confirmPassword', () {
    expect(Validators.confirmPassword('Abcdef1!', 'Abcdef1!'), isNull);
    expect(Validators.confirmPassword('Abcdef1?', 'Abcdef1!'), 'Passwords do not match');
    expect(Validators.confirmPassword('', 'x'), isNotNull);
  });

  test('loginPassword requires 6+ characters', () {
    expect(Validators.loginPassword('123456'), isNull);
    expect(Validators.loginPassword('12345'), isNotNull);
    expect(Validators.loginPassword(''), isNotNull);
  });

  group('mobile (country phone rules, ported from web)', () {
    test('India: 10 digits starting 6–9', () {
      expect(Validators.mobile('9876543210', '+91'), isNull);
      expect(Validators.mobile('5876543210', '+91'), contains('India'));
      expect(Validators.mobile('987654321', '+91'), isNotNull);
    });

    test('UK: mobile starting with 7', () {
      expect(Validators.mobile('7911123456', '+44'), isNull);
      expect(Validators.mobile('2011123456', '+44'), isNotNull);
    });

    test('unknown dial code falls back to 5–15 digits', () {
      expect(Validators.mobile('12345', '+999'), isNull);
      expect(Validators.mobile('1234', '+999'), isNotNull);
    });

    test('requires a value and a country', () {
      expect(Validators.mobile('', '+91'), contains('required'));
      expect(Validators.mobile('9876543210', null), contains('country'));
    });
  });

  test('optionalEmail', () {
    expect(Validators.optionalEmail(''), isNull);
    expect(Validators.optionalEmail('a@b.co'), isNull);
    expect(Validators.optionalEmail('not-an-email'), isNotNull);
  });

  test('otp is exactly 6 digits', () {
    expect(Validators.otp('123456'), isNull);
    expect(Validators.otp('12345'), isNotNull);
    expect(Validators.otp('12345a'), isNotNull);
    expect(Validators.otp(''), isNotNull);
  });
}
