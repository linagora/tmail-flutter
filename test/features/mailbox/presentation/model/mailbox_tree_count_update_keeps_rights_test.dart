import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';

void main() {
  final folderId = MailboxId(Id('folder'));

  PresentationMailbox allowedFolder() => PresentationMailbox(
    folderId,
    name: MailboxName('Reports'),
    unreadEmails: UnreadEmails(UnsignedInt(3)),
    totalEmails: TotalEmails(UnsignedInt(5)),
    rights: {
      anyoneIdentifier: [postingRight],
    },
  );

  MailboxTree treeWith(PresentationMailbox mailbox) {
    final root = MailboxNode.root();
    root.addChildNode(MailboxNode(mailbox));
    return MailboxTree(root);
  }

  test('should keep subaddressing allowed after the unread count of a folder changes', () {
    final tree = treeWith(allowedFolder());

    tree.updateMailboxUnreadCountById(folderId, -1);

    final item = tree.findNode((node) => node.item.id == folderId)!.item;
    expect(item.unreadEmails?.value.value, 2);
    expect(item.isSubaddressingAllowed, isTrue);
  });

  test('should keep subaddressing allowed after the total count of a folder changes', () {
    final tree = treeWith(allowedFolder());

    tree.updateMailboxTotalEmailsCountById(folderId, -1);

    final item = tree.findNode((node) => node.item.id == folderId)!.item;
    expect(item.totalEmails?.value.value, 4);
    expect(item.isSubaddressingAllowed, isTrue);
  });
}
