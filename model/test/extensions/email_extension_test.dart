import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/email/email_property.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';

void main() {
  group('EmailExtension::hasReadReceipt:', () {
    final mdnHeader = EmailHeader(EmailProperty.headerMdnKey, 'user@example.com');
    final inbox = PresentationMailbox(MailboxId(Id('inbox')), role: PresentationMailbox.roleInbox);
    final sent = PresentationMailbox(MailboxId(Id('sent')), role: PresentationMailbox.roleSent);

    Email emailIn(
      PresentationMailbox? mailbox, {
      bool hasMdnHeader = true,
      bool isMdnSent = false,
    }) => Email(
      headers: {if (hasMdnHeader) mdnHeader},
      keywords: {if (isMdnSent) KeyWordIdentifier.mdnSent: true},
      mailboxIds: {if (mailbox != null) mailbox.id: true},
    );

    Map<MailboxId, PresentationMailbox> mapOf(PresentationMailbox mailbox) => {mailbox.id: mailbox};

    test('Should return true when the email contains a Disposition-Notification-To header, has no \$mdnsent keyword, and is not in the sent mailbox', () {
      expect(emailIn(inbox).hasReadReceipt(mapOf(inbox)), isTrue);
    });

    test('Should return false when the email contains the \$mdnsent keyword', () {
      expect(emailIn(inbox, isMdnSent: true).hasReadReceipt(mapOf(inbox)), isFalse);
    });

    test('Should return false when the email does not contain a Disposition-Notification-To header', () {
      expect(emailIn(inbox, hasMdnHeader: false).hasReadReceipt(mapOf(inbox)), isFalse);
    });

    test('Should return false when the email is in the sent mailbox', () {
      expect(emailIn(sent).hasReadReceipt(mapOf(sent)), isFalse);
    });

    test('Should return true when mailboxCurrent is null, the email contains a Disposition-Notification-To header, and has no \$mdnsent keyword', () {
      expect(emailIn(null).hasReadReceipt({}), isTrue);
    });
  });

  group('EmailExtension::onBehalfSenderOf:', () {
    final teamAddress = EmailAddress('Team', 'team@example.com');
    final writerAddress = EmailAddress('Alice', 'alice@example.com');

    test('Should return the sender when it differs from every from address', () {
      final email = Email(from: {teamAddress}, sender: {writerAddress});

      expect(email.onBehalfSenderOf(email.from), writerAddress);
    });

    test('Should return null when the sender is also a from address, ignoring case', () {
      final email = Email(
        from: {teamAddress, writerAddress},
        sender: {EmailAddress('Alice', 'ALICE@example.com ')},
      );

      expect(email.onBehalfSenderOf(email.from), isNull);
    });

    test('Should return null when the sender is missing or empty', () {
      expect(Email().onBehalfSenderOf({teamAddress}), isNull);
      expect(Email(sender: {}).onBehalfSenderOf({teamAddress}), isNull);
      expect(
        Email(sender: {EmailAddress('Nobody', null)}).onBehalfSenderOf({teamAddress}),
        isNull,
      );
    });

    test('Should return the sender when the email has no from', () {
      expect(Email(sender: {writerAddress}).onBehalfSenderOf(null), writerAddress);
    });
  });
}
