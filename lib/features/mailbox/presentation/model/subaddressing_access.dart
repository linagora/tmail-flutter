import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';

/// What the user may do with the sub-address of a folder.
enum SubaddressingAccess {
  none,
  copyOnly,
  /// A grant on a folder whose sub-address cannot be delivered stays revocable.
  disallowOnly,
  manage;

  /// James shows and accepts a change to the `anyone` rights of a team folder only for a manager.
  static SubaddressingAccess of(
    PresentationMailbox mailbox, {
    required bool isSupported,
    required String userEmail,
    required Map<MailboxId, PresentationMailbox> mailboxMap,
  }) {
    if (!isSupported) return none;
    final access = _ofFolder(mailbox, userEmail, mailboxMap);
    if (mailbox.hasSubaddressSafePath(mailboxMap)) return access;
    return access == manage ? disallowOnly : none;
  }

  static SubaddressingAccess _ofFolder(
    PresentationMailbox mailbox,
    String userEmail,
    Map<MailboxId, PresentationMailbox> mailboxMap,
  ) {
    if (mailbox.isPersonal) return manage;
    if (!mailbox.isSubaddressableTeamFolder(mailboxMap)) return none;
    return mailbox.mayAdministerRights(userEmail) ? manage : copyOnly;
  }
}
