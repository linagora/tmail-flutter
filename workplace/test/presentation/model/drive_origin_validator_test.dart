import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/model/drive_origin_validator.dart';

const _origin = 'https://drive.example.com';
const _otherOrigin = 'https://evil.example.com';
const _client = 'client-xyz';

void main() {
  group('DriveOriginValidator', () {
    const validator = DriveOriginValidator();

    test('null origin → false', () {
      expect(validator.isValid(null, intentOrigin: _origin), isFalse);
    });

    test('origin matches intentOrigin → true', () {
      expect(validator.isValid(_origin, intentOrigin: _origin), isTrue);
    });

    test('mismatched origin → false', () {
      expect(validator.isValid(_otherOrigin, intentOrigin: _origin), isFalse);
    });

    test('an intent client id is not an origin → false', () {
      expect(validator.isValid(_client, intentOrigin: _origin), isFalse);
    });

    test('data: URI intent (opaque origin "null") accepts "null"', () {
      expect(validator.isValid('null', intentOrigin: 'null'), isTrue);
    });

    test('"*" is rejected, also for a data: URI intent', () {
      expect(validator.isValid('*', intentOrigin: 'null'), isFalse);
      expect(validator.isValid('*', intentOrigin: _origin), isFalse);
    });
  });

  group('isValidDriveClient', () {
    test('null → false', () {
      expect(isValidDriveClient(null), isFalse);
    });

    test('empty string → false', () {
      expect(isValidDriveClient(''), isFalse);
    });

    test('whitespace-only → false', () {
      expect(isValidDriveClient('   '), isFalse);
    });

    test('wildcard "*" → false', () {
      expect(isValidDriveClient('*'), isFalse);
    });

    test('valid client id → true', () {
      expect(isValidDriveClient(_client), isTrue);
    });
  });
}
