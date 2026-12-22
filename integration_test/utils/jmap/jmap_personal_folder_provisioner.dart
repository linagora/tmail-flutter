import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/patch_object.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/set/set_mailbox_method.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/set/set_mailbox_response.dart';
import 'package:uuid/uuid.dart';

import 'jmap_test_client.dart';

/// Creates, renames and fills a personal folder straight through JMAP, as another client would.
class JmapPersonalFolderProvisioner {
  Future<MailboxId> create(String folderName) async {
    final client = await JmapTestClient.current();
    final createId = Id(const Uuid().v1());
    final response = await client.execute(
      SetMailboxMethod(client.accountId)
        ..addCreate(
          createId,
          Mailbox(name: MailboxName(folderName), isSubscribed: IsSubscribed(true)),
        ),
      SetMailboxResponse.deserialize,
    );
    return response.created?[createId]?.id ??
        (throw StateError('Folder "$folderName" was not created: ${response.notCreated}'));
  }

  Future<void> rename(MailboxId folderId, String newName) async {
    final client = await JmapTestClient.current();
    final response = await client.execute(
      SetMailboxMethod(client.accountId)
        ..addUpdates({folderId.id: PatchObject({'name': newName})}),
      SetMailboxResponse.deserialize,
    );
    if (response.updated?.containsKey(folderId.id) != true) {
      throw StateError('Folder was not renamed: ${response.notUpdated}');
    }
  }

  /// Adds an unread email, which changes only the counters of the folder.
  Future<void> addUnreadEmail(MailboxId folderId, {required String subject}) async {
    final client = await JmapTestClient.current();
    final createId = Id(const Uuid().v1());
    final response = await client.execute(
      SetEmailMethod(client.accountId)
        ..addCreate(createId, Email(mailboxIds: {folderId: true}, subject: subject)),
      SetEmailResponse.deserialize,
    );
    if (response.created?[createId] == null) {
      throw StateError('Email was not created: ${response.notCreated}');
    }
  }
}
