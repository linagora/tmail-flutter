import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:model/model.dart';

import 'jmap_test_client.dart';

/// Reads the `Sender` header of a received email, as the server stored it.
class JmapInboxSenderReader {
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
    if (matched.length != 1) {
      throw StateError('sender: expected one email, found ${matched.length}');
    }
    return matched.single.sender;
  }
}
