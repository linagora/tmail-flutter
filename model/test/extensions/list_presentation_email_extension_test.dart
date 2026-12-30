import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/model.dart';

void main() {
  final teamId = MailboxId(Id('team-inbox'));
  final inboxId = MailboxId(Id('inbox'));
  final archiveId = MailboxId(Id('archive'));
  final mailboxes = {
    teamId: PresentationMailbox(
      teamId,
      parentId: MailboxId(Id('team')),
      namespace: Namespace('TeamMailbox[bob-guests@example.com]'),
    ),
    inboxId: PresentationMailbox(inboxId, role: PresentationMailbox.roleInbox),
    archiveId: PresentationMailbox(archiveId, role: PresentationMailbox.roleArchive),
  };

  PresentationEmail mail(MailboxId id) => PresentationEmail(
    id: EmailId(id.id),
    mailboxIds: {id: true},
  );

  final team = mail(teamId);
  final personal = mail(inboxId);
  final unknown = mail(MailboxId(Id('unknown')));

  void checkSelection(
    String name,
    List<PresentationEmail> selected,
    List<PresentationEmail> expected,
  ) {
    test('Archive for $name', () {
      expect(selected.archivableEmails(mailboxes), expected);
      expect(selected.isArchiveMessageEnabled(mailboxes), expected.isNotEmpty);
    });
  }

  checkSelection('team mail only', [team], []);
  checkSelection('personal mail only', [personal], [personal]);
  checkSelection('mixed mail', [team, personal], [personal]);
  checkSelection('already archived mail', [mail(archiveId)], []);
  checkSelection('an unknown mailbox', [unknown], [unknown]);
  checkSelection('an empty selection', [], []);
}
