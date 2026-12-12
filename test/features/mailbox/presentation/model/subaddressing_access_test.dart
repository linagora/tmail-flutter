import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/subaddressing_access.dart';

void main() {
  const userEmail = 'alice@example.com';
  final teamNamespace = Namespace('TeamMailbox[team@example.com]');
  final teamRoot = PresentationMailbox(
    MailboxId(Id('team-root')),
    name: MailboxName('team'),
    namespace: teamNamespace,
  );
  final teamInbox = PresentationMailbox(
    MailboxId(Id('team-inbox')),
    name: MailboxName('INBOX'),
    parentId: teamRoot.id,
    namespace: teamNamespace,
  );

  PresentationMailbox teamFolder(String id, String name, MailboxId parentId, {Map<String, List<String>?>? rights}) =>
      PresentationMailbox(
        MailboxId(Id(id)),
        name: MailboxName(name),
        parentId: parentId,
        namespace: teamNamespace,
        rights: rights,
      );

  group('SubaddressingAccess.of', () {
    final managedFolder = teamFolder('managed', 'Project', teamRoot.id, rights: {userEmail: ['l', 'r', 'a']});
    final memberFolder = teamFolder('member', 'Project', teamRoot.id, rights: {userEmail: ['l', 'r']});
    final mailboxes = [teamRoot, teamInbox, managedFolder, memberFolder];

    SubaddressingAccess accessOf(PresentationMailbox mailbox, {bool isSupported = true}) =>
        SubaddressingAccess.of(mailbox, isSupported: isSupported, userEmail: userEmail, mailboxes: mailboxes);

    test('should let a team manager manage and a team member copy', () {
      expect(accessOf(managedFolder), SubaddressingAccess.manage);
      expect(accessOf(memberFolder), SubaddressingAccess.copyOnly);
    });

    test('should give nothing on the team root or a first-level system folder, even to a manager', () {
      final managerRights = {userEmail: ['a']};
      final managedRoot = PresentationMailbox(teamRoot.id, name: teamRoot.name, namespace: teamNamespace, rights: managerRights);
      final managedInbox = teamFolder('team-inbox', 'INBOX', teamRoot.id, rights: managerRights);

      expect(accessOf(managedRoot), SubaddressingAccess.none);
      expect(accessOf(managedInbox), SubaddressingAccess.none);
    });

    test('should give nothing when the server does not support subaddressing', () {
      expect(accessOf(managedFolder, isSupported: false), SubaddressingAccess.none);
      expect(accessOf(PresentationMailbox(MailboxId(Id('personal'))), isSupported: false), SubaddressingAccess.none);
    });

    test('should only let a manager disallow on a folder whose sub-address James cannot deliver', () {
      final managedSpace = teamFolder('space', 'Sub Space', teamRoot.id, rights: {userEmail: ['a']});
      final memberSpace = teamFolder('member-space', 'Sub Space', teamRoot.id);
      final personalAccent = PresentationMailbox(MailboxId(Id('accent')), name: MailboxName('Báo'));
      final all = [...mailboxes, managedSpace, memberSpace, personalAccent];

      expect(SubaddressingAccess.of(managedSpace, isSupported: true, userEmail: userEmail, mailboxes: all), SubaddressingAccess.disallowOnly);
      expect(SubaddressingAccess.of(personalAccent, isSupported: true, userEmail: userEmail, mailboxes: all), SubaddressingAccess.disallowOnly);
      expect(SubaddressingAccess.of(memberSpace, isSupported: true, userEmail: userEmail, mailboxes: all), SubaddressingAccess.none);
    });

    test('should still let a manager manage after an unread count update of the folder', () {
      final tree = MailboxTree(MailboxNode.root()
        ..addChildNode(MailboxNode(teamRoot)..addChildNode(MailboxNode(managedFolder))));

      tree.updateMailboxUnreadCountById(managedFolder.id, 1);

      expect(accessOf(tree.findNode((node) => node.item.id == managedFolder.id)!.item), SubaddressingAccess.manage);
    });

    test('should climb within the folder namespace when another team has a folder with the parent id', () {
      final otherNamespace = Namespace('TeamMailbox[other@example.com]');
      final parent = teamFolder('shared', 'Beta', teamRoot.id);
      final leaf = teamFolder('leaf', 'Leaf', parent.id, rights: {userEmail: ['a']});
      final otherParent = PresentationMailbox(
        parent.id, name: MailboxName('Sub Space'), parentId: MailboxId(Id('other-root')), namespace: otherNamespace);

      expect(
        SubaddressingAccess.of(leaf, isSupported: true, userEmail: userEmail, mailboxes: [teamRoot, parent, leaf, otherParent]),
        SubaddressingAccess.manage,
      );
    });

    test('should let the user manage a personal folder', () {
      expect(accessOf(PresentationMailbox(MailboxId(Id('personal')), name: MailboxName('Work'))), SubaddressingAccess.manage);
    });
  });

  group('MailboxTree.getSubaddressDetailUnderTeamRoot', () {
    final project = teamFolder('project', 'Project', teamRoot.id);
    final archive = teamFolder('archive', 'Archive2024', project.id);
    final orphan = teamFolder('orphan', 'Orphan', MailboxId(Id('unknown-parent')));

    MailboxTree treeOf(List<PresentationMailbox> mailboxes) => MailboxTree(
          MailboxNode.root()..childrenItems = mailboxes.map((mailbox) => MailboxNode(mailbox)).toList(),
        );

    final tree = treeOf([teamRoot, teamInbox, project, archive, orphan]);

    test('should join server names under the team root with dots', () {
      expect(tree.getSubaddressDetailUnderTeamRoot(project), 'Project');
      expect(tree.getSubaddressDetailUnderTeamRoot(archive), 'Project.Archive2024');
      expect(tree.getSubaddressDetailUnderTeamRoot(teamInbox), 'INBOX');
    });

    test('should return null for the team root, an unknown folder or an unknown ancestor', () {
      expect(tree.getSubaddressDetailUnderTeamRoot(teamRoot), isNull);
      expect(tree.getSubaddressDetailUnderTeamRoot(teamFolder('missing', 'Missing', teamRoot.id)), isNull);
      expect(tree.getSubaddressDetailUnderTeamRoot(orphan), isNull);
    });

    test('should return null for a folder whose top-level folder is shared through ACL, not a team root', () {
      final delegatedNamespace = Namespace('Delegated[bob@example.com]');
      final sharedRoot = PresentationMailbox(
        MailboxId(Id('shared-root')), name: MailboxName('Shared'), namespace: delegatedNamespace);
      final sharedChild = PresentationMailbox(
        MailboxId(Id('shared-child')), name: MailboxName('Child'), parentId: sharedRoot.id, namespace: delegatedNamespace);

      expect(treeOf([sharedRoot, sharedChild]).getSubaddressDetailUnderTeamRoot(sharedChild), isNull);
    });

    test('should return null when a name in the path cannot be delivered by James', () {
      final spaced = teamFolder('spaced', 'Sub Space', project.id);

      expect(treeOf([teamRoot, project, spaced]).getSubaddressDetailUnderTeamRoot(spaced), isNull);
    });

    test('should return null instead of looping when a folder is its own parent', () {
      final selfParent = teamFolder('loop', 'Loop', MailboxId(Id('loop')));

      expect(treeOf([teamRoot, selfParent]).getSubaddressDetailUnderTeamRoot(selfParent), isNull);
    });

    test('should climb within the folder namespace when two teams share a parent id', () {
      final otherNamespace = Namespace('TeamMailbox[other@example.com]');
      final otherRoot = PresentationMailbox(MailboxId(Id('other-root')), name: MailboxName('other'), namespace: otherNamespace);
      final otherParent = PresentationMailbox(
        MailboxId(Id('shared')), name: MailboxName('Alpha'), parentId: otherRoot.id, namespace: otherNamespace);
      final parent = teamFolder('shared', 'Beta', teamRoot.id);
      final leaf = teamFolder('leaf', 'Leaf', parent.id);

      expect(
        treeOf([otherRoot, otherParent, teamRoot, parent, leaf]).getSubaddressDetailUnderTeamRoot(leaf),
        'Beta.Leaf',
      );
    });
  });

  group('MailboxTree.getSubaddressDetail', () {
    final work = PresentationMailbox(MailboxId(Id('work')), name: MailboxName('Work'));
    final reports = PresentationMailbox(MailboxId(Id('reports')), name: MailboxName('Reports'), parentId: work.id);
    final unnamed = PresentationMailbox(MailboxId(Id('unnamed')), parentId: work.id);

    MailboxTree treeOf(List<PresentationMailbox> mailboxes) => MailboxTree(
          MailboxNode.root()..childrenItems = mailboxes.map((mailbox) => MailboxNode(mailbox)).toList(),
        );

    test('should join server names from the top-level folder down with dots', () {
      final tree = treeOf([work, reports]);

      expect(tree.getSubaddressDetail(work), 'Work');
      expect(tree.getSubaddressDetail(reports), 'Work.Reports');
    });

    test('should return null for an unknown ancestor, a nameless folder or a parent loop', () {
      final loopA = PresentationMailbox(MailboxId(Id('a')), name: MailboxName('A'), parentId: MailboxId(Id('b')));
      final loopB = PresentationMailbox(MailboxId(Id('b')), name: MailboxName('B'), parentId: loopA.id);

      expect(treeOf([reports]).getSubaddressDetail(reports), isNull);
      expect(treeOf([work, unnamed]).getSubaddressDetail(unnamed), isNull);
      expect(treeOf([loopA, loopB]).getSubaddressDetail(loopA), isNull);
    });
  });
}
