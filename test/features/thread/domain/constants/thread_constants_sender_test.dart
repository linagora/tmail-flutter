import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/email_property.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/email_extension.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';

void main() {
  group('Sender of an opened email:', () {
    test('SHOULD request the sender WHEN the email content is fetched', () {
      expect(ThreadConstants.propertiesGetEmailContent.value, contains(EmailProperty.sender));
    });

    test('SHOULD request the sender WHEN the detailed email is fetched', () {
      expect(ThreadConstants.propertiesGetDetailedEmail.value, contains(EmailProperty.sender));
    });

    test('SHOULD keep the sender WHEN the email becomes a detailed email', () {
      final sender = {EmailAddress('Writer', 'writer@domain.tld')};

      expect(Email(id: EmailId(Id('email')), sender: sender).toDetailedEmail().sender, sender);
    });
  });
}
