import 'package:core/utils/mail/mail_address.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/mail_address_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';

void main() {
  group('MailAddressExtension.asEmailAddress', () {
    test('should keep a quoted local part holding "+" as a valid unlabeled recipient', () {
      final emailAddress = MailAddress.validateAddress('"john+doe smith"@example.com').asEmailAddress();

      expect(emailAddress.name, isNull);
      expect(emailAddress.email, equals('"john+doe smith"@example.com'));
      expect(EmailUtils.isValidEmail(emailAddress.email!), isTrue);
    });

    test('should still label a subaddress of an unquoted local part', () {
      final emailAddress = MailAddress.validateAddress('user+my folder@example.com').asEmailAddress();

      expect(emailAddress.name, equals('user [my folder]'));
      expect(emailAddress.email, equals('user+my%20folder@example.com'));
    });

    test('should keep an already encoded subaddress and label it with the decoded folder name', () {
      final emailAddress = MailAddress.validateAddress('bob+C%C3%B4ng%20vi%E1%BB%87c@example.com').asEmailAddress();

      expect(emailAddress.name, equals('bob [Công việc]'));
      expect(emailAddress.email, equals('bob+C%C3%B4ng%20vi%E1%BB%87c@example.com'));
    });

    test('should drop encoded control and bidi characters from the label only', () {
      final emailAddress = MailAddress.validateAddress('bob+a%0D%0Ab%E2%80%AEc@example.com').asEmailAddress();

      expect(emailAddress.name, equals('bob [abc]'));
      expect(emailAddress.email, equals('bob+a%0D%0Ab%E2%80%AEc@example.com'));
    });
  });
}
