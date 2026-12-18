import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/mailbox/presentation_mailbox.dart';

import '../wait_for_condition.dart';
import 'jmap_test_client.dart';

/// Reads the Sent copy of a message as the server stored it, with its keywords and raw headers.
class JmapSentEmailReader {
  const JmapSentEmailReader();

  Future<Email> read(String subject) => readFrom(PresentationMailbox.roleSent, subject);

  Future<Email> readFrom(Role role, String subject) async {
    final client = await JmapTestClient.current();
    final sentId = await client.mailboxIdByRole(role);
    Email? sent;
    await waitForCondition(
      () async {
        final query = await client.execute(
          QueryEmailMethod(client.accountId)
            ..addFilters(EmailFilterCondition(inMailbox: sentId, subject: subject))
            ..addLimit(UnsignedInt(1)),
          QueryEmailResponse.deserialize,
        );
        if (query.ids.isEmpty) return false;
        final get = await client.execute(
          GetEmailMethod(client.accountId)
            ..addIds(query.ids.toSet())
            ..addProperties(Properties({'keywords', 'headers'})),
          GetEmailResponse.deserialize,
        );
        sent = get.list.single;
        return true;
      },
      reason: 'the message stored in ${role.value}',
    );
    return sent!;
  }
}
