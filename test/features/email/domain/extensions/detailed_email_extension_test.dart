import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/detailed_email_extension.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/detailed_email_hive_cache_extension.dart';
import 'package:tmail_ui_user/features/email/domain/model/detailed_email.dart';

void main() {
  group('DetailedEmail offline cache:', () {
    DetailedEmail detailedEmail({Set<EmailAddress>? sender}) => DetailedEmail(
      emailId: EmailId(Id('email-id')),
      createdTime: DateTime(2026),
      sender: sender,
    );

    test('SHOULD keep the sender WHEN the email goes through the offline cache', () {
      final sender = {EmailAddress('Writer', 'writer@domain.tld')};

      final restored = detailedEmail(sender: sender)
          .toHiveCache()
          .toDetailedEmailWithContent('<p>body</p>');

      expect(restored.sender, sender);
    });

    test('SHOULD keep no sender WHEN the cached email has none', () {
      final restored = detailedEmail()
          .toHiveCache()
          .toDetailedEmailWithContent('<p>body</p>');

      expect(restored.sender, isNull);
    });

    test('SHOULD keep the sender WHEN the email content moves to a file', () {
      final sender = {EmailAddress('Writer', 'writer@domain.tld')};

      expect(detailedEmail(sender: sender).fromEmailContentPath('/path').sender, sender);
    });
  });
}
