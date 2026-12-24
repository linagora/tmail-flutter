import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';

void main() {
  group('PresentationMailboxExtension - isValidRuleActionTarget', () {
    final teamNamespace = Namespace('Delegated[team@example.com]');

    PresentationMailbox createMailbox({
      String id = 'mailbox_id',
      Role? role,
      String? name,
      String? parentId,
      Namespace? namespace,
    }) {
      return PresentationMailbox(
        MailboxId(Id(id)),
        role: role,
        name: name != null ? MailboxName(name) : null,
        parentId: parentId != null ? MailboxId(Id(parentId)) : null,
        namespace: namespace,
      );
    }

    final teamRoot = createMailbox(
      id: 'team_root',
      name: 'Team',
      namespace: teamNamespace,
    );
    final teamProject = createMailbox(
      id: 'team_project',
      name: 'Project',
      parentId: teamRoot.id.id.value,
      namespace: teamNamespace,
    );

    PresentationMailbox createTeamChild(String name, PresentationMailbox parent) {
      return createMailbox(
        id: 'team_$name',
        name: name,
        parentId: parent.id.id.value,
        namespace: teamNamespace,
      );
    }

    Map<MailboxId, PresentationMailbox> mapOf(List<PresentationMailbox> mailboxes) =>
        {for (final mailbox in mailboxes) mailbox.id: mailbox};

    List<PresentationMailbox> createTeamChildrenNamedLikeSystemFolders(
      PresentationMailbox parent,
    ) =>
        ['Outbox', 'outbox', 'Drafts', 'Templates']
            .map((name) => createTeamChild(name, parent))
            .toList();

    test('should be false for Outbox', () {
      expect(
        createMailbox(role: PresentationMailbox.roleOutbox).isValidRuleActionTarget({}),
        isFalse,
      );
    });

    test('should be false for Outbox identified by name', () {
      expect(
        createMailbox(name: PresentationMailbox.outboxRole).isValidRuleActionTarget({}),
        isFalse,
      );
    });

    test('should be false for Drafts', () {
      expect(
        createMailbox(role: PresentationMailbox.roleDrafts).isValidRuleActionTarget({}),
        isFalse,
      );
    });

    test('should be false for Templates', () {
      expect(
        createMailbox(role: PresentationMailbox.roleTemplates).isValidRuleActionTarget({}),
        isFalse,
      );
    });

    test('should be true for Inbox, Archive, Trash and custom folders', () {
      final validMailboxes = [
        createMailbox(role: PresentationMailbox.roleInbox),
        createMailbox(role: PresentationMailbox.roleArchive),
        createMailbox(role: PresentationMailbox.roleTrash),
        createMailbox(name: 'Custom folder'),
      ];

      expect(
        validMailboxes.every((mailbox) => mailbox.isValidRuleActionTarget({})),
        isTrue,
      );
    });

    test('should be false for first-level team Outbox, Drafts and Templates regardless of case', () {
      final teamSystemFolders = createTeamChildrenNamedLikeSystemFolders(teamRoot);
      final mailboxMap = mapOf([teamRoot, ...teamSystemFolders]);

      expect(
        teamSystemFolders.any((mailbox) => mailbox.isValidRuleActionTarget(mailboxMap)),
        isFalse,
      );
    });

    test('should be true for nested team folders named Outbox, Drafts or Templates', () {
      final nestedFolders = createTeamChildrenNamedLikeSystemFolders(teamProject);
      final mailboxMap = mapOf([teamRoot, teamProject, ...nestedFolders]);

      expect(
        nestedFolders.every((mailbox) => mailbox.isValidRuleActionTarget(mailboxMap)),
        isTrue,
      );
    });

    test('should be true for team root and team custom folders', () {
      final mailboxMap = mapOf([teamRoot, teamProject]);

      expect(
        [teamRoot, teamProject].every((mailbox) => mailbox.isValidRuleActionTarget(mailboxMap)),
        isTrue,
      );
    });

    test('should be false for subfolders of personal Outbox, Drafts and Templates', () {
      final systemFolders = [
        createMailbox(id: 'outbox', role: PresentationMailbox.roleOutbox),
        createMailbox(id: 'drafts', role: PresentationMailbox.roleDrafts),
        createMailbox(id: 'templates', role: PresentationMailbox.roleTemplates),
      ];
      final subfolders = systemFolders
          .map((folder) => createMailbox(
                id: '${folder.id.id.value}_child',
                name: 'Invoices',
                parentId: folder.id.id.value,
              ))
          .toList();
      final mailboxMap = mapOf([...systemFolders, ...subfolders]);

      expect(
        subfolders.where((mailbox) => mailbox.isValidRuleActionTarget(mailboxMap)),
        isEmpty,
      );
    });

    test('should be false for every level below a first-level team Drafts', () {
      final teamDrafts = createTeamChild('Drafts', teamRoot);
      final archive = createTeamChild('Archive', teamDrafts);
      final archive2026 = createTeamChild('2026', archive);
      final mailboxMap = mapOf([teamRoot, teamDrafts, archive, archive2026]);

      expect(archive.isValidRuleActionTarget(mailboxMap), isFalse);
      expect(archive2026.isValidRuleActionTarget(mailboxMap), isFalse);
    });

    test('should stop on a parent cycle instead of looping forever', () {
      final first = createMailbox(id: 'first', name: 'First', parentId: 'second');
      final second = createMailbox(id: 'second', name: 'Second', parentId: 'first');

      expect(first.isValidRuleActionTarget(mapOf([first, second])), isTrue);
    });
  });

  group('PresentationMailboxExtension - isTeamMailboxRoot', () {
    PresentationMailbox createMailbox({
      String? namespace,
      String? parentIdVal,
    }) {
      return PresentationMailbox(
        MailboxId(Id('mailbox')),
        namespace: namespace != null ? Namespace(namespace) : null,
        parentId: parentIdVal != null ? MailboxId(Id(parentIdVal)) : null,
      );
    }

    test('Should be true for a top-level mailbox in a TeamMailbox namespace', () {
      final mailbox = createMailbox(namespace: 'TeamMailbox[team@example.com]');

      expect(mailbox.isTeamMailboxRoot, isTrue);
    });

    test('Should be false for a child folder of a team mailbox', () {
      final mailbox = createMailbox(
        namespace: 'TeamMailbox[team@example.com]',
        parentIdVal: 'team-root',
      );

      expect(mailbox.isTeamMailboxRoot, isFalse);
    });

    test('Should be false for a top-level folder shared through ACL', () {
      final mailbox = createMailbox(namespace: 'Delegated[bob@example.com]');

      expect(mailbox.isTeamMailboxes, isTrue);
      expect(mailbox.isTeamMailboxRoot, isFalse);
    });

    test('Should be false for a personal mailbox', () {
      expect(createMailbox(namespace: 'Personal').isTeamMailboxRoot, isFalse);
    });

    test('Should be false for a mailbox without namespace', () {
      expect(createMailbox().isTeamMailboxRoot, isFalse);
    });
  });

  group('PresentationMailboxExtension - isSubaddressableTeamFolder', () {
    final teamNamespace = Namespace('TeamMailbox[team@example.com]');
    final teamRoot = PresentationMailbox(
      MailboxId(Id('team-root')),
      name: MailboxName('team'),
      namespace: teamNamespace,
    );

    PresentationMailbox teamChild(String id, String name, {String parent = 'team-root'}) =>
        PresentationMailbox(
          MailboxId(Id(id)),
          name: MailboxName(name),
          parentId: MailboxId(Id(parent)),
          namespace: teamNamespace,
        );

    final teamInbox = teamChild('team-inbox', 'INBOX');
    final teamProject = teamChild('team-project', 'Project');
    final nestedTrash = teamChild('team-project-trash', 'Trash', parent: 'team-project');
    final nestedTemplates = teamChild('team-project-templates', 'Templates', parent: 'team-project');
    final mailboxMap = {
      for (final mailbox in [teamRoot, teamInbox, teamProject, nestedTrash, nestedTemplates])
        mailbox.id: mailbox,
    };

    test('should accept a team folder and a nested folder named like a system one', () {
      expect(teamProject.isSubaddressableTeamFolder(mailboxMap), isTrue);
      expect(nestedTrash.isSubaddressableTeamFolder(mailboxMap), isTrue);
    });

    test('should refuse the team root, a first-level system folder and any Templates folder', () {
      expect(teamRoot.isSubaddressableTeamFolder(mailboxMap), isFalse);
      expect(teamInbox.isSubaddressableTeamFolder(mailboxMap), isFalse);
      expect(nestedTemplates.isSubaddressableTeamFolder(mailboxMap), isFalse);
    });

    test('should refuse a personal folder and a folder shared through ACL', () {
      final personalFolder = PresentationMailbox(
        MailboxId(Id('personal')),
        name: MailboxName('Project'),
        parentId: MailboxId(Id('personal-parent')),
      );
      final sharedFolder = PresentationMailbox(
        MailboxId(Id('shared')),
        name: MailboxName('Project'),
        parentId: MailboxId(Id('shared-parent')),
        namespace: Namespace('Delegated[bob@example.com]'),
      );

      expect(personalFolder.isSubaddressableTeamFolder(mailboxMap), isFalse);
      expect(sharedFolder.isSubaddressableTeamFolder(mailboxMap), isFalse);
    });
  });

  group('PresentationMailboxExtension - mayAdministerRights', () {
    PresentationMailbox withRights(Map<String, List<String>?>? rights) =>
        PresentationMailbox(MailboxId(Id('folder')), rights: rights);

    test('should be true when the user entry holds the administer right, ignoring case', () {
      expect(
        withRights({'Alice@Example.com': ['l', 'r', 'a']}).mayAdministerRights('alice@example.com'),
        isTrue,
      );
    });

    test('should be false without the administer right, for another user or without rights', () {
      expect(withRights({'alice@example.com': ['l', 'r']}).mayAdministerRights('alice@example.com'), isFalse);
      expect(withRights({'bob@example.com': ['a']}).mayAdministerRights('alice@example.com'), isFalse);
      expect(withRights({'anyone': ['a']}).mayAdministerRights('alice@example.com'), isFalse);
      expect(withRights(null).mayAdministerRights('alice@example.com'), isFalse);
    });
  });

  group('PresentationMailboxExtension - hasSubaddressablePath', () {
    final teamNamespace = Namespace('TeamMailbox[team@example.com]');
    final teamRoot = PresentationMailbox(
      MailboxId(Id('root')),
      name: MailboxName('Team With Space'),
      namespace: teamNamespace,
    );

    PresentationMailbox folder(String id, String name, {MailboxId? parentId, Namespace? namespace}) =>
        PresentationMailbox(MailboxId(Id(id)), name: MailboxName(name), parentId: parentId, namespace: namespace);

    test('should accept plain names, ignoring the team root name', () {
      final project = folder('project', 'Sub#Hash!Bang_Under-Dash9', parentId: teamRoot.id, namespace: teamNamespace);
      final mailboxMap = {for (final mailbox in [teamRoot, project]) mailbox.id: mailbox};

      expect(project.hasSubaddressablePath(mailboxMap), isTrue);
    });

    test('should accept any name that percent-encoding can carry', () {
      for (final name in ['Sub Space', 'Sub+Plus', 'Sub@At', 'Báo', 'Clients-été', '"q"', 'a,b', '(c)', '50%', 'Q%41']) {
        final mailbox = folder('encodable', name);
        expect(mailbox.hasSubaddressablePath({mailbox.id: mailbox}), isTrue, reason: name);
      }
    });

    test('should reject an empty name and a name holding the "." or "/" James splits folders on', () {
      for (final name in ['a.b', '.', 'North/South', '/', '']) {
        final mailbox = folder('unaddressable', name);
        expect(mailbox.hasSubaddressablePath({mailbox.id: mailbox}), isFalse, reason: name);
      }
    });

    test('should reject a folder without a name', () {
      final nameless = PresentationMailbox(MailboxId(Id('nameless')));

      expect(nameless.hasSubaddressablePath({nameless.id: nameless}), isFalse);
    });

    test('should accept a folder under an ancestor whose name needs encoding', () {
      final parent = folder('parent', 'My Projects');
      final child = folder('child', 'Alpha', parentId: parent.id);

      expect(child.hasSubaddressablePath({parent.id: parent, child.id: child}), isTrue);
    });

    test('should reject a folder under an ancestor holding "."', () {
      final parent = folder('parent', 'v1.0');
      final child = folder('child', 'Alpha', parentId: parent.id);

      expect(child.hasSubaddressablePath({parent.id: parent, child.id: child}), isFalse);
    });

    test('should reject a parent chain that loops, as no address can be built for it', () {
      final a = folder('a', 'A', parentId: MailboxId(Id('b')));
      final b = folder('b', 'B', parentId: a.id);

      expect(a.hasSubaddressablePath({a.id: a, b.id: b}), isFalse);
    });

    test('should reject a folder whose parent is unknown, as no address can be built for it', () {
      final orphan = folder('orphan', 'Alpha', parentId: MailboxId(Id('missing')));

      expect(orphan.hasSubaddressablePath({orphan.id: orphan}), isFalse);
    });
  });
}
