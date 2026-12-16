import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:model/model.dart';

import '../wait_for_condition.dart';
import 'jmap_test_client.dart';

/// The Inbox holds no email with the subject yet, as before its delivery.
class EmailNotDeliveredException implements Exception {
  const EmailNotDeliveredException();

  @override
  String toString() => 'sender: no email with the subject yet';
}

/// More than one email has the subject, so which one was sent cannot be told: waiting will not fix it.
class AmbiguousSubjectException implements Exception {
  final int matchCount;

  const AmbiguousSubjectException(this.matchCount);

  @override
  String toString() => 'sender: expected one email with the subject, found $matchCount';
}

/// Reads the `Sender` header of a received email, as the server stored it.
class JmapInboxSenderReader {
  /// Waits until the email titled [subject] reaches the Inbox, then checks its `Sender` is [senderEmail] alone, or absent.
  Future<void> expectSender(String subject, String? senderEmail) async {
    final sender = await waitForSenderOf(subject);
    expect(
      sender?.map((address) => address.email),
      senderEmail == null ? isNull : equals([senderEmail]),
    );
  }

  Future<Set<EmailAddress>?> waitForSenderOf(String subject) async {
    Set<EmailAddress>? sender;
    // Delivery to the Inbox is asynchronous after the send resolves.
    await waitForCondition(
      () async {
        try {
          sender = await senderOf(subject);
          return true;
        } on EmailNotDeliveredException {
          return false;
        }
      },
      interval: const Duration(seconds: 1),
    );
    return sender;
  }

  Future<Set<EmailAddress>?> senderOf(String subject) async {
    final client = await JmapTestClient.current();
    final inboxId = await client.mailboxIdByRole(PresentationMailbox.roleInbox);
    final query = await client.execute(
      QueryEmailMethod(client.accountId)
        ..addFilters(EmailFilterCondition(inMailbox: inboxId, subject: subject))
        ..addLimit(UnsignedInt(50)),
      QueryEmailResponse.deserialize,
    );
    final get = await client.execute(
      GetEmailMethod(client.accountId)
        ..addIds(query.ids)
        ..addProperties(Properties({'id', 'subject', 'sender'})),
      GetEmailResponse.deserialize,
    );
    // The filter matches substrings, so keep the exact subject only.
    final matched = get.list.where((email) => email.subject == subject);
    if (matched.isEmpty) throw const EmailNotDeliveredException();
    if (matched.length > 1) throw AmbiguousSubjectException(matched.length);
    return matched.single.sender;
  }
}
