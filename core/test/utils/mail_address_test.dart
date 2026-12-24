import 'package:core/domain/exceptions/address_exception.dart';
import 'package:core/utils/mail/domain.dart';
import 'package:core/utils/mail/mail_address.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const String GOOD_LOCAL_PART = "\"quoted@local part\"";
  const String GOOD_QUOTED_LOCAL_PART = "\"quoted@local part\"@james.apache.org";
  const String GOOD_ADDRESS = "server-dev@james.apache.org";
  final Domain GOOD_DOMAIN = Domain.of("james.apache.org");

  final List<String> goodAddresses = [
    GOOD_ADDRESS,
    GOOD_QUOTED_LOCAL_PART,
    "server-dev@james-apache.org",
    "server-dev@[127.0.0.1]",
    "server.dev@james.apache.org",
    "\\.server-dev@james.apache.org",
    "Abc@10.42.0.1",
    "Abc.123@example.com",
    "user+mailbox/department=shipping@example.com",
    "user+mailbox@example.com",
    "user+folder@james.apache.org",
    "user+my folder@domain.com",
    "user+Dossier d'été@domain.com",
    "\"Abc@def\"@example.com",
    "\"Fred Bloggs\"@example.com",
    "\"Joe.\\Blow\"@example.com",
    "!#\$%&'*+-/=?^_`.{|}~@example.com"
  ];

  final List<String> badAddresses = [
    "",
    "server-dev",
    "server-dev@",
    "[]",
    "server-dev@[]",
    "server-dev@#",
    "quoted local-part@james.apache.org",
    "quoted@local-part@james.apache.org",
    "local-part.@james.apache.org",
    ".local-part@james.apache.org",
    "local-part@.james.apache.org",
    "local-part@james.apache.org.",
    "local-part@james.apache..org",
    "server-dev@-james.apache.org",
    "server-dev@james.apache.org-",
    "server-dev@#james.apache.org",
    "server-dev@#123james.apache.org",
    "server-dev@#-123.james.apache.org",
    "server-dev@james. apache.org",
    "server-dev@james\\.apache.org",
    "server-dev@[300.0.0.1]",
    "server-dev@[127.0.1]",
    "server-dev@[0127.0.0.1]",
    "server-dev@[127.0.1.1a]",
    "server-dev@[127\\.0.1.1]",
    "server-dev@#123",
    "server-dev@#123.apache.org",
    "server-dev@[127.0.1.1.1]",
    "server-dev@[127.0.1.-1]",
    "ue%Z@131m",
    "server-dev@euples.4",
    "u3Ze@#1",
    "user+@domain.com",
    "user+ @domain.com",
    "user+#folder@domain.com",
    "user+test-_.!~*'() @domain.com",
    "\"a..b\"@domain.com", // jakarta.mail is unable to handle this so we better reject it
    "server-dev\\.@james.apache.org", // jakarta.mail is unable to handle this so we better reject it
    "a..b@domain.com",
    // According to wikipedia these addresses are valid but as jakarta.mail is unable
    // to work with them we shall rather reject them (note that this is not breaking retro-compatibility)
    "Loïc.Accentué@voilà.fr8",
    "pelé@exemple.com",
    "δοκιμή@παράδειγμα.δοκιμή",
    "我買@屋企.香港",
    "二ノ宮@黒川.日本",
    "медведь@с-балалайкой.рф",
    "संपर्क@डाटामेल.भारत"
  ];

  group('MailAddress simple test', () {
    test('MailAddress.validateAddress() should be return MailAddress when address valid', () {
      MailAddress mailAddress = MailAddress.validateAddress('user@example.com');
      expect(mailAddress.localPart, equals('user'));
      expect(mailAddress.domain.name(), equals('example.com'));
    });

    test('MailAddress.validateAddress() should be throw AddressException when address missing @', () {
      expect(
        () => MailAddress.validateAddress('userexample.com'),
        throwsA(isA<AddressException>().having(
          (e) => e.message,
          'message',
          'Did not find @ between local-part and domain at position 16 in "userexample.com"')
        )
      );
    });

    test('MailAddress.validateAddress() should be throw AddressException when address empty local-part', () {
      expect(
        () => MailAddress.validateAddress('@example.com'),
        throwsA(isA<AddressException>().having(
          (e) => e.message,
          'message',
          'No local-part (user account) found at position 1  in "@example.com"')
        )
      );
    });

    test('MailAddress.validateAddress() should be throw AddressException when address empty domain', () {
      expect(
        () => MailAddress.validateAddress('user@'),
        throwsA(isA<AddressException>().having(
          (e) => e.message,
          'message',
          'No domain found at position 6 in "user@"')
        )
      );
    });

    test('MailAddress.validateAddress() should be throw AddressException when address with a hyphen "-"', () {
      expect(
        () => MailAddress.validateAddress('user@-example.com'),
        throwsA(isA<AddressException>().having(
          (e) => e.message,
          'message',
          'Domain name cannot begin or end with a hyphen "-" at position 14 in "user@-example.com"')
        )
      );
    });
  });

  group('MailAddress advanced test', () {
    group('MailAddress.validateAddress() should not throw any exceptions with the list of good address', () {
      for (var arg in goodAddresses) {
        test(arg, () {
          expect(() => MailAddress.validateAddress(arg), returnsNormally);
        });
      }
    });

    group('MailAddress.validateAddress() should throw an AddressException with a list of bad address', () {
      for (var arg in badAddresses) {
        test(arg, () {
          expect(() => MailAddress.validateAddress(arg), throwsA(const TypeMatcher<AddressException>()));
        });
      }
    });

    test('MailAddress.validateLocalPartAndDomain() should not throw any exceptions with good address have LocalPart and Domain', () {
      expect(() => MailAddress.validateLocalPartAndDomain(localPart: 'local-part', domain: 'domain'), returnsNormally);
    });

    test('MailAddress.validateLocalPartAndDomain() should throw an AddressException with bad address have LocalPart and Domain', () {
      expect(() => MailAddress.validateLocalPartAndDomain(localPart: 'local-part', domain: '-domain'), throwsA(const TypeMatcher<AddressException>()));
    });

    test('MailAddress.validateAddress() should not throw any exceptions with mail address is GOOD_QUOTED_LOCAL_PART', () {
      expect(() => MailAddress.validateAddress(GOOD_QUOTED_LOCAL_PART), returnsNormally);
    });

    test('MailAddress.getDomain() should return GOOD_DOMAIN with address is GOOD_ADDRESS', () {
      final mailAddress = MailAddress.validateAddress(GOOD_ADDRESS);
      expect(mailAddress.getDomain(), equals(GOOD_DOMAIN));
    });

    test('MailAddress.getLocalPart() should return GOOD_LOCAL_PART with address is GOOD_QUOTED_LOCAL_PART', () {
      final mailAddress = MailAddress.validateAddress(GOOD_QUOTED_LOCAL_PART);
      expect(mailAddress.getLocalPart(), equals(GOOD_LOCAL_PART));
    });

    test('MailAddress.toString() should return GOOD_ADDRESS with address is GOOD_ADDRESS', () {
      final mailAddress = MailAddress.validateAddress(GOOD_ADDRESS);
      expect(mailAddress.toString(), equals(GOOD_ADDRESS));
    });

    test('MailAddress.encodeLocalPartDetails() should work with characters to encode', () {
      final mailAddress = MailAddress.validateAddress("user+my folder@domain.com");
      expect(mailAddress.asEncodedString(), equals("user+my%20folder@domain.com"));
    });

    test('MailAddress.encodeLocalPartDetails() should work with many characters to encode', () {
      final mailAddress = MailAddress.validateAddress("user+Dossier d'été@domain.com");
      expect(mailAddress.asEncodedString(), equals("user+Dossier%20d%27%C3%A9t%C3%A9@domain.com"));
    });

    test('MailAddress.encodeLocalPartDetails() should encode the rights characters', () {
      final mailAddress = MailAddress.validateAddress("user+test-_.!~'() @domain.com");
      expect(mailAddress.asEncodedString(), equals("user+test-_.%21~%27%28%29%20@domain.com"));
    });

    test('asEncodedString() should keep a quoted local part holding "+" unchanged', () {
      for (final address in ['"+"@a', '"john+doe smith"@example.com']) {
        final mailAddress = MailAddress.validateAddress(address);
        final encoded = mailAddress.asEncodedString();

        expect(encoded, equals(mailAddress.asString()));
        expect(MailAddress.validateAddress(encoded), equals(mailAddress));
      }
    });

    test('a quoted local part holding "+" should have no details', () {
      final mailAddress = MailAddress.validateAddress('"john+doe smith"@example.com');
      expect(mailAddress.getLocalPartDetails(), isNull);
      expect(mailAddress.getLocalPartWithoutDetails(), equals('"john+doe smith"'));
      expect(mailAddress.stripDetails(), equals(mailAddress));
    });

    test('asEncodedString() should still encode a quote in the details of an unquoted local part', () {
      final mailAddress = MailAddress.validateAddress('user+a"b"@domain.com');

      expect(mailAddress.getLocalPartDetails(), equals('a"b"'));
      expect(mailAddress.asEncodedString(), equals('user+a%22b%22@domain.com'));
    });

    test('asEncodedString() should keep details that are already percent-encoded', () {
      for (final address in [
        'user+My%20Folder@domain.com',
        'user+C%C3%B4ng%20vi%E1%BB%87c@domain.com',
        'user+a%2Bb@domain.com',
        'user+x%40y@domain.com',
        'user+My%20Folder.a%2bb@domain.com',
        'user+Q%2541@domain.com',
        'user+My_Team-Folder~1%20a@domain.com',
      ]) {
        expect(MailAddress.validateAddress(address).asEncodedString(), equals(address));
      }
    });

    test('asEncodedString() should encode details that are raw or not validly percent-encoded', () {
      const encodedByRaw = {
        'user+Reports@domain.com': 'user+Reports@domain.com',
        'user+My Folder@domain.com': 'user+My%20Folder@domain.com',
        'user+50%@domain.com': 'user+50%25@domain.com',
        'user+Q%4@domain.com': 'user+Q%254@domain.com',
        'user+Q%4G@domain.com': 'user+Q%254G@domain.com',
        'user+My%20Other Folder@domain.com': 'user+My%2520Other%20Folder@domain.com',
        'user+a b+c@domain.com': 'user+a%20b%2Bc@domain.com',
        'user+Công+việc@domain.com': 'user+C%C3%B4ng%2Bvi%E1%BB%87c@domain.com',
        'user+%FF@domain.com': 'user+%25FF@domain.com',
      };
      encodedByRaw.forEach((raw, encoded) {
        expect(MailAddress.validateAddress(raw).asEncodedString(), equals(encoded));
      });
    });

    test('asEncodedString() should keep details an address can hold, which their receiver may not decode', () {
      for (final address in [
        'leave+t=abc@list.com',
        "user+!a#b\$c&d'e/f=g?h^i`j{k|l}m~n@domain.com",
        'me+shop+2024@domain.com',
        'leave+5%+a+50%@list.com',
        'user+a%20b+c@domain.com',
      ]) {
        expect(MailAddress.validateAddress(address).asEncodedString(), equals(address));
      }
    });

    test('sendableDetails should refuse what an address cannot hold', () {
      for (final details in ['', '#todo', 'a*b', 'a b', 'a@b', 'a,b', 'é', '50%', '#a+b', 'a*b+c', 'a b+c']) {
        expect(MailAddress.sendableDetails.hasMatch(details), isFalse, reason: details);
      }
    });

    test('asEncodedString() should give the same address when applied twice', () {
      for (final raw in ['My Folder', 'Công việc', 'a+b', 't=abc', 'a b+c', '50%', 'Q%4', '%FF', 'My%20Folder']) {
        final once = MailAddress.validateAddress('user+$raw@domain.com').asEncodedString();
        expect(MailAddress.validateAddress(once).asEncodedString(), equals(once), reason: raw);
      }
    });

    test('customUriEncode() should always encode "%", so a folder named as an escape keeps its name', () {
      expect(MailAddress.customUriEncode('Q%41'), equals('Q%2541'));
    });

    test('getReadableLocalPartDetails() should decode only details that are validly percent-encoded', () {
      String? readable(String address) =>
          MailAddress.validateAddress(address).getReadableLocalPartDetails();

      expect(readable('user+C%C3%B4ng%20vi%E1%BB%87c@domain.com'), equals('Công việc'));
      expect(readable('user+My Folder@domain.com'), equals('My Folder'));
      expect(readable('user+50%@domain.com'), equals('50%'));
      expect(readable('user+%FF@domain.com'), equals('%FF'));
      expect(readable('user@domain.com'), isNull);
    });

    test('getLocalPartDetails() should work', () {
      final mailAddress = MailAddress.validateAddress("user+details@domain.com");
      expect(mailAddress.getLocalPartDetails(), equals("details"));
    });

    test('getLocalPartWithoutDetails() should work', () {
      final mailAddress = MailAddress.validateAddress("user+details@domain.com");
      expect(mailAddress.getLocalPartWithoutDetails(), equals("user"));
    });

    test('stripDetails() should work', () {
      final mailAddress = MailAddress.validateAddress("user+details@domain.com");
      expect(mailAddress.stripDetails().asString(), equals("user@domain.com"));
    });

    test('stripDetails() should work with encoded local part', () {
      final mailAddress = MailAddress.validateAddress("user+Dossier%20d%27%C3%A9t%C3%A9@domain.com");
      expect(mailAddress.stripDetails().asString(), equals("user@domain.com"));
    });

    test('stripDetails() should work when local part needs encoding', () {
      final mailAddress = MailAddress.validateAddress("user+super folder@domain.com");
      expect(mailAddress.stripDetails().asString(), equals("user@domain.com"));
    });

  });
}