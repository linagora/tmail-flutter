import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/patch_object.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/query/query_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/model.dart';

import '../wait_for_condition.dart';
import 'jmap_test_client.dart';

/// Changes read/star flags or adds a keyword to emails found by subject, as another client would.
class JmapEmailFlagsUpdater {
  Future<void> update({
    required List<String> subjects,
    bool? isRead,
    bool? isStar,
    KeyWordIdentifier? keyword,
  }) async {
    final client = await JmapTestClient.current();
    final emailIds = await _findEmailIds(client, subjects);
    // One Set per flag: updates are keyed by email id, so a second flag would overwrite the first.
    if (isRead != null) {
      await _set(client, emailIds.generateMapUpdateObjectMarkAsRead(
        isRead ? ReadActions.markAsRead : ReadActions.markAsUnread,
      ));
    }
    if (isStar != null) {
      await _set(client, emailIds.generateMapUpdateObjectMarkAsStar(
        isStar ? MarkStarAction.markStar : MarkStarAction.unMarkStar,
      ));
    }
    if (keyword != null) {
      await _set(client, emailIds.generateMapUpdateObjectLabel(keyword));
    }
  }

  Future<void> _set(JmapTestClient client, Map<Id, PatchObject> updates) async {
    final response = await client.execute(
      SetEmailMethod(client.accountId)..addUpdates(updates),
      SetEmailResponse.deserialize,
    );
    if (!(response.updated?.keys.toSet() ?? {}).containsAll(updates.keys)) {
      throw StateError('flags: not updated: ${response.notUpdated}');
    }
  }

  Future<List<EmailId>> _findEmailIds(JmapTestClient client, List<String> subjects) async {
    // The current mailbox in these scenarios is the Inbox; a self-sent mail also has a Sent copy.
    final inboxId = await client.mailboxIdByRole(PresentationMailbox.roleInbox);
    final emailIds = <EmailId>[];
    for (final subject in subjects.toSet()) {
      // Submitting a mail returns before the server delivers it to the Inbox.
      await waitForCondition(
        () async {
          final matched = await _emailIdsWithSubject(client, inboxId, subject);
          emailIds.addAll(matched);
          return matched.isNotEmpty;
        },
        reason: 'flags: "$subject" in the Inbox',
      );
    }
    return emailIds;
  }

  Future<List<EmailId>> _emailIdsWithSubject(
    JmapTestClient client,
    MailboxId inboxId,
    String subject,
  ) async {
    final query = await client.execute(
      QueryEmailMethod(client.accountId)
        ..addFilters(EmailFilterCondition(inMailbox: inboxId, subject: subject))
        ..addLimit(UnsignedInt(50)),
      QueryEmailResponse.deserialize,
    );
    if (query.ids.isEmpty) return const [];
    final get = await client.execute(
      GetEmailMethod(client.accountId)
        ..addIds(query.ids)
        ..addProperties(Properties({'id', 'subject'})),
      GetEmailResponse.deserialize,
    );
    // The filter matches substrings, so keep exact subjects only.
    return get.list
        .where((email) => email.subject == subject)
        .map((email) => email.id!)
        .toList();
  }
}
