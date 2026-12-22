import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:model/mailbox/presentation_mailbox.dart';

import '../test_timeouts.dart';
import '../wait_for_condition.dart';
import 'jmap_test_client.dart';

/// Waits for the email with [subject] to reach the inbox and returns its HTML
/// body as stored on the server, i.e. exactly what was sent.
Future<String> receivedHtmlBody(String subject) async {
  final client = await JmapTestClient.current();
  final inboxId = await client.mailboxIdByRole(PresentationMailbox.roleInbox);
  String? html;
  await waitForCondition(
    () async {
      final query = await client.execute(
        QueryEmailMethod(client.accountId)
          ..addFilters(
            EmailFilterCondition(inMailbox: inboxId, subject: subject),
          )
          ..addLimit(UnsignedInt(1)),
        QueryEmailResponse.deserialize,
      );
      if (query.ids.isEmpty) return false;
      final get = await client.execute(
        GetEmailMethod(client.accountId)
          ..addIds(query.ids.toSet())
          ..addProperties(Properties({'htmlBody', 'bodyValues'}))
          ..addFetchHTMLBodyValues(true),
        GetEmailResponse.deserialize,
      );
      final received = get.list.single;
      final partId = received.htmlBody?.first.partId;
      html = received.bodyValues?[partId]?.value;
      return html != null;
    },
    timeout: TestTimeouts.long,
    interval: const Duration(seconds: 1),
    reason: 'sent email to reach the inbox',
  );
  return html!;
}
