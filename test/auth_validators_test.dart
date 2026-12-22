import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/utils/auth_validators.dart';

void main() {
  group('Assignment 1 authentication validation', () {
    test('accepts a valid email and trims surrounding whitespace', () {
      expect(AuthValidators.email('student@example.com'), isNull);
      expect(AuthValidators.email(' student@example.com '), isNull);
    });
    test('rejects invalid and missing email addresses', () {
      for (final email in [null, '', 'student', 'a@b', 'a b@example.com']) {
        expect(AuthValidators.email(email), isNotNull);
      }
    });
    test('requires a nonblank full name', () {
      expect(AuthValidators.name('Ayesha Khan'), isNull);
      for (final name in [null, '', '   ']) {
        expect(AuthValidators.name(name), isNotNull);
      }
    });
    test('enforces the existing six-character password minimum', () {
      expect(AuthValidators.password('123456'), isNull);
      expect(AuthValidators.password('12345'), isNotNull);
      expect(AuthValidators.password(null), isNotNull);
    });
    test('requires an exact password confirmation', () {
      expect(AuthValidators.confirmPassword('secret', 'secret'), isNull);
      expect(AuthValidators.confirmPassword('Secret', 'secret'), isNotNull);
      expect(AuthValidators.confirmPassword(null, 'secret'), isNotNull);
    });
  });
}
