import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/utils/writer_address.dart';

void main() {
  const address = 'writer@domain.tld';

  Identity identity({String? name, String? email = address}) =>
      Identity(id: IdentityId(Id('identity')), name: name, email: email);

  group('writerAddressFor', () {
    test('SHOULD name the writer after the identity with the same address, case and spaces ignored', () {
      expect(
        writerAddressFor(address, [identity(name: ' Writer ', email: ' WRITER@domain.tld ')]),
        EmailAddress('Writer', address),
      );
    });

    test('SHOULD leave the writer nameless WHEN no identity has the address', () {
      expect(writerAddressFor(address, [identity(name: 'Other', email: 'other@domain.tld')]), EmailAddress(null, address));
    });

    test('SHOULD leave the writer nameless WHEN the identity name is blank', () {
      expect(writerAddressFor(address, [identity(name: '  ')]), EmailAddress(null, address));
    });

    test('SHOULD leave the writer nameless WHEN the identity name only repeats the address', () {
      expect(writerAddressFor(address, [identity(name: address.toUpperCase())]), EmailAddress(null, address));
    });

    test('SHOULD leave the writer nameless WHEN there is no identity', () {
      expect(writerAddressFor(address, const []), EmailAddress(null, address));
    });
  });
}
