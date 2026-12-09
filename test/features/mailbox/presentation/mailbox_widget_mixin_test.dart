import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mixin/mailbox_widget_mixin.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_actions.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/subaddressing_access.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class _MailboxWidgetMixinHolder with MailboxWidgetMixin {}

class _DelegatedFoldersHolder with MailboxWidgetMixin {
  @override
  bool get canCreateFilter => false;

  @override
  bool get canRecoverDeletedMessages => false;
}

void main() {
  group('MailboxWidgetMixin::isSubaddressingSupported::test', () {

    test(
        'should return true '
            'when the server advertizes true',
            () {

          // arrange
          final session = Session(
              {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({"subaddressingSupported": true})},
              {AccountId(Id("1")): Account(AccountName("name"), true, false, {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({"subaddressingSupported": true})})},
              {}, UserName(''), Uri(), Uri(), Uri(), Uri(), State(''));

          // act
          final isSubAddressingSupported = session.isSubAddressingSupported(AccountId(Id("1")));

          // assert
          expect(isSubAddressingSupported, true);
        });

    test(
        'should return false '
            'when the server advertizes false',
            () {

          // arrange
          final session = Session(
              {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({"subaddressingSupported": false})},
              {AccountId(Id("1")): Account(AccountName("name"), true, false, {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({"subaddressingSupported": false})})},
              {}, UserName(''), Uri(), Uri(), Uri(), Uri(), State(''));

          // act
          final isSubAddressingSupported = session.isSubAddressingSupported(AccountId(Id("1")));

          // assert
          expect(isSubAddressingSupported, false);
        });

    test(
        'should return false '
            'when the server advertizes nothing',
            () {

          // arrange
          final session = Session(
              {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({})},
              {AccountId(Id("1")): Account(AccountName("name"), true, false, {CapabilityIdentifier.jmapTeamMailboxes: DefaultCapability({})})},
              {}, UserName(''), Uri(), Uri(), Uri(), Uri(), State(''));

          // act
          final isSubAddressingSupported = session.isSubAddressingSupported(AccountId(Id("1")));

          // assert
          expect(isSubAddressingSupported, false);
        });
  });

  group('MailboxWidgetMixin::listContextMenuItemAction::openInNewTab', () {
    final mixinHolder = _MailboxWidgetMixinHolder();
    final teamNamespace = Namespace('TeamMailbox[team@example.com]');

    setUp(() => PlatformInfo.isTestingForWeb = true);
    tearDown(() => PlatformInfo.isTestingForWeb = false);

    List<MailboxActions> actionsOf(PresentationMailbox mailbox) =>
        mixinHolder
            .listContextMenuItemAction(
              mailbox,
              false,
              false,
              SubaddressingAccess.none,
              ImagePaths(),
              AppLocalizations(),
            )
            .map((item) => item.action)
            .toList();

    test(
      'should not offer open in new tab for a team mailbox root',
      () {
        final teamMailboxRoot = PresentationMailbox(
          MailboxId(Id('team-root')),
          namespace: teamNamespace,
          isSubscribed: IsSubscribed(true),
        );

        expect(
          actionsOf(teamMailboxRoot),
          isNot(contains(MailboxActions.openInNewTab)),
        );
      },
    );

    test(
      'should offer open in new tab for a top-level folder shared through ACL',
      () {
        final sharedTopLevelFolder = PresentationMailbox(
          MailboxId(Id('shared-folder')),
          namespace: Namespace('Delegated[bob@example.com]'),
          isSubscribed: IsSubscribed(true),
        );

        expect(
          actionsOf(sharedTopLevelFolder),
          contains(MailboxActions.openInNewTab),
        );
      },
    );

    test(
      'should offer open in new tab for a team mailbox child folder',
      () {
        final teamMailboxChild = PresentationMailbox(
          MailboxId(Id('team-inbox')),
          parentId: MailboxId(Id('team-root')),
          namespace: teamNamespace,
          isSubscribed: IsSubscribed(true),
        );

        expect(
          actionsOf(teamMailboxChild),
          contains(MailboxActions.openInNewTab),
        );
      },
    );
  });

  group('MailboxWidgetMixin::createFilter', () {
    final inbox = PresentationMailbox(
      MailboxId(Id('inbox')),
      role: PresentationMailbox.roleInbox,
    );
    final personalFolder = PresentationMailbox(MailboxId(Id('personal-folder')));

    List<MailboxActions> contextMenuActionsOf(MailboxWidgetMixin mixinHolder, PresentationMailbox mailbox) =>
        mixinHolder
            .listContextMenuItemAction(
              mailbox,
              false,
              false,
              SubaddressingAccess.none,
              ImagePaths(),
              AppLocalizations(),
            )
            .map((item) => item.action)
            .toList();

    List<MailboxActions> popupMenuActionsOf(MailboxWidgetMixin mixinHolder, PresentationMailbox mailbox) =>
        mixinHolder
            .getListPopupMenuItemAction(
              AppLocalizations(),
              ImagePaths(),
              mailbox,
              false,
              false,
              SubaddressingAccess.none,
            )
            .map((item) => item.action)
            .whereType<MailboxActions>()
            .toList();

    test('should offer create filter on a default and a personal folder by default', () {
      final holder = _MailboxWidgetMixinHolder();

      expect(contextMenuActionsOf(holder, inbox), [MailboxActions.newSubfolder, MailboxActions.createFilter]);
      expect(contextMenuActionsOf(holder, personalFolder), contains(MailboxActions.createFilter));
      expect(popupMenuActionsOf(holder, personalFolder), contains(MailboxActions.createFilter));
    });

    test('should not offer create filter on any folder when the holder turns it off', () {
      final holder = _DelegatedFoldersHolder();

      expect(contextMenuActionsOf(holder, inbox), [MailboxActions.newSubfolder]);
      expect(contextMenuActionsOf(holder, personalFolder), isNot(contains(MailboxActions.createFilter)));
      expect(popupMenuActionsOf(holder, inbox), [MailboxActions.newSubfolder]);
      expect(popupMenuActionsOf(holder, personalFolder), isNot(contains(MailboxActions.createFilter)));
    });
  });

  group('MailboxWidgetMixin::recoverDeletedMessages', () {
    final trash = PresentationMailbox(
      MailboxId(Id('trash')),
      role: PresentationMailbox.roleTrash,
    );

    List<MailboxActions> contextMenuActionsOf(MailboxWidgetMixin mixinHolder, {required bool vaultSupported}) =>
        mixinHolder
            .listContextMenuItemAction(trash, false, vaultSupported, SubaddressingAccess.none, ImagePaths(), AppLocalizations())
            .map((item) => item.action)
            .toList();

    List<MailboxActions> popupMenuActionsOf(MailboxWidgetMixin mixinHolder, {required bool vaultSupported}) =>
        mixinHolder
            .getListPopupMenuItemAction(AppLocalizations(), ImagePaths(), trash, false, vaultSupported, SubaddressingAccess.none)
            .map((item) => item.action)
            .whereType<MailboxActions>()
            .toList();

    test('should offer recover deleted messages on Trash when the vault is supported', () {
      final holder = _MailboxWidgetMixinHolder();

      expect(contextMenuActionsOf(holder, vaultSupported: true), contains(MailboxActions.recoverDeletedMessages));
      expect(popupMenuActionsOf(holder, vaultSupported: true), contains(MailboxActions.recoverDeletedMessages));
    });

    test('should not offer recover deleted messages on Trash when the vault is not supported', () {
      final holder = _MailboxWidgetMixinHolder();

      expect(contextMenuActionsOf(holder, vaultSupported: false), isNot(contains(MailboxActions.recoverDeletedMessages)));
      expect(popupMenuActionsOf(holder, vaultSupported: false), isNot(contains(MailboxActions.recoverDeletedMessages)));
    });

    test('should not offer recover deleted messages on Trash when the holder turns it off', () {
      final holder = _DelegatedFoldersHolder();

      expect(contextMenuActionsOf(holder, vaultSupported: true), isNot(contains(MailboxActions.recoverDeletedMessages)));
      expect(popupMenuActionsOf(holder, vaultSupported: true), isNot(contains(MailboxActions.recoverDeletedMessages)));
    });
  });

  group('MailboxWidgetMixin::subaddressing', () {
    final holder = _MailboxWidgetMixinHolder();
    final teamNamespace = Namespace('TeamMailbox[team@example.com]');

    PresentationMailbox teamFolder({bool isAllowed = false}) => PresentationMailbox(
          MailboxId(Id('team-project')),
          name: MailboxName('Project'),
          parentId: MailboxId(Id('team-root')),
          namespace: teamNamespace,
          isSubscribed: IsSubscribed(true),
          rights: {
            if (isAllowed) 'anyone': ['p'],
          },
        );

    List<MailboxActions> subaddressingActionsOf(
      PresentationMailbox mailbox,
      SubaddressingAccess access,
    ) =>
        holder
            .getListPopupMenuItemAction(AppLocalizations(), ImagePaths(), mailbox, false, false, access)
            .map((item) => item.action)
            .whereType<MailboxActions>()
            .where((action) => const [
                  MailboxActions.allowSubaddressing,
                  MailboxActions.disallowSubaddressing,
                  MailboxActions.copySubaddress,
                ].contains(action))
            .toList();

    test('should offer allow to a team manager when subaddressing is off', () {
      expect(
        subaddressingActionsOf(teamFolder(), SubaddressingAccess.manage),
        [MailboxActions.allowSubaddressing],
      );
    });

    test('should offer disallow and copy to a team manager when subaddressing is on', () {
      expect(
        subaddressingActionsOf(teamFolder(isAllowed: true), SubaddressingAccess.manage),
        [MailboxActions.disallowSubaddressing, MailboxActions.copySubaddress],
      );
    });

    test('should offer only copy to a team member when subaddressing is on', () {
      expect(
        subaddressingActionsOf(teamFolder(isAllowed: true), SubaddressingAccess.copyOnly),
        [MailboxActions.copySubaddress],
      );
    });

    test('should offer nothing to a team member when subaddressing is off', () {
      expect(subaddressingActionsOf(teamFolder(), SubaddressingAccess.copyOnly), isEmpty);
    });

    test('should offer only disallow on an allowed folder whose sub-address cannot be delivered', () {
      expect(
        subaddressingActionsOf(teamFolder(isAllowed: true), SubaddressingAccess.disallowOnly),
        [MailboxActions.disallowSubaddressing],
      );
      expect(subaddressingActionsOf(teamFolder(), SubaddressingAccess.disallowOnly), isEmpty);
    });

    test('should offer nothing when subaddressing is not available', () {
      expect(subaddressingActionsOf(teamFolder(isAllowed: true), SubaddressingAccess.none), isEmpty);
    });

    test('should keep allow, disallow and copy on a personal folder', () {
      final personalFolder = PresentationMailbox(
        MailboxId(Id('personal-folder')),
        rights: {'anyone': ['p']},
      );

      expect(
        subaddressingActionsOf(personalFolder, SubaddressingAccess.manage),
        [MailboxActions.disallowSubaddressing, MailboxActions.copySubaddress],
      );
      expect(
        subaddressingActionsOf(PresentationMailbox(MailboxId(Id('personal-folder'))), SubaddressingAccess.manage),
        [MailboxActions.allowSubaddressing],
      );
    });
  });
}
