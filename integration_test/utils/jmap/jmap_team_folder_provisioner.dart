import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/set/set_mailbox_method.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/set/set_mailbox_response.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:tmail_ui_user/features/mailbox/data/network/mailbox_api.dart';
import 'package:uuid/uuid.dart';

import 'jmap_test_client.dart';

/// Creates folders under a team mailbox root straight through JMAP.
class JmapTeamFolderProvisioner {
  Future<void> create({
    required String teamMailboxEmail,
    required String folderName,
  }) async {
    final client = await JmapTestClient.current();
    final rootId = await _teamRootId(client, teamMailboxEmail);
    final response = await client.execute(
      SetMailboxMethod(client.accountId)
        ..addCreate(
          Id(const Uuid().v1()),
          Mailbox(
            name: MailboxName(folderName),
            parentId: rootId,
            isSubscribed: IsSubscribed(true),
          ),
        ),
      SetMailboxResponse.deserialize,
    );
    if (response.created?.isNotEmpty != true) {
      throw StateError('Team folder "$folderName" was not created');
    }
  }

  Future<MailboxId> _teamRootId(JmapTestClient client, String teamMailboxEmail) async {
    final namespace = Namespace('$teamMailboxNamespacePrefix$teamMailboxEmail]');
    final response = await MailboxAPI(client.httpClient, const Uuid())
        .getAllMailbox(client.session, client.accountId);
    final root = response.mailboxes.where(
      (mailbox) => mailbox.namespace == namespace && mailbox.parentId == null,
    );
    if (root.isEmpty) {
      throw StateError('No root for team mailbox $teamMailboxEmail');
    }
    return root.first.id!;
  }
}
