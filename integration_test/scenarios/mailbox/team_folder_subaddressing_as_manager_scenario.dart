import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../robots/abstract/abstract_mailbox_menu_robot.dart';
import '../../utils/backend_reset_client.dart';
import '../../utils/jmap/jmap_team_folder_provisioner.dart';

class TeamFolderSubaddressingAsManagerScenario extends BaseTestScenario {
  const TeamFolderSubaddressingAsManagerScenario(super.$, super.robots);

  static const _teamMailboxName = 'bob-guests';
  static const _teamMailboxEmail = '$_teamMailboxName@example.com';
  static const _folderName = 'Reports';
  static const _folderSubaddress = '<$_teamMailboxName+$_folderName@example.com>';

  @override
  Future<void> runTestLogic() async {
    final l10n = AppLocalizations();
    final mailboxMenuRobot = robots.mailboxMenuRobot();

    await BackendResetClient.setTeamMailboxRole('bob', TeamMailboxRole.manager);
    await JmapTeamFolderProvisioner().create(
      teamMailboxEmail: _teamMailboxEmail,
      folderName: _folderName,
    );

    await robots.commonRobot().refreshMailboxesUntilShown(_folderName);
    await robots.threadRobot().openMailbox();
    await mailboxMenuRobot.navigation.scrollToMailbox(
      mailboxMenuRobot.mailboxItemByExactName(_teamMailboxName),
    );
    await mailboxMenuRobot.navigation.tapMailbox(
      mailboxMenuRobot.mailboxItemByName(_teamMailboxName),
    );
    await mailboxMenuRobot.navigation.scrollToMailbox(
      mailboxMenuRobot.mailboxItemByExactName(_folderName),
    );

    await _allowSubaddressing(mailboxMenuRobot, l10n);
    await _copySubaddress(mailboxMenuRobot, l10n);
    // Last step: the open menu would block the next long press on web.
    await _expectNoSubaddressingActionOn(mailboxMenuRobot, l10n, _teamMailboxName);
  }

  Future<void> _allowSubaddressing(
    AbstractMailboxMenuRobot mailboxMenuRobot,
    AppLocalizations l10n,
  ) async {
    await mailboxMenuRobot.navigation.longPressMailbox(
      mailboxMenuRobot.mailboxItemByExactName(_folderName),
    );
    await mailboxMenuRobot.assertion.expectContextMenuActions(
      shown: {l10n.allowSubaddressing},
      hidden: {l10n.disallowSubaddressing, l10n.copySubaddress},
    );
    await robots.commonRobot().selectContextMenuItemByName(l10n.allowSubaddressing);
    await mailboxMenuRobot.assertion.expectTextShown(_folderSubaddress);

    await mailboxMenuRobot.folder.confirmAllowSubaddressing();
    await mailboxMenuRobot.assertion.expectSubaddressingAllowed(_folderName);
  }

  Future<void> _copySubaddress(
    AbstractMailboxMenuRobot mailboxMenuRobot,
    AppLocalizations l10n,
  ) async {
    await mailboxMenuRobot.navigation.longPressMailbox(
      mailboxMenuRobot.mailboxItemByExactName(_folderName),
    );
    await mailboxMenuRobot.assertion.expectContextMenuActions(
      shown: {l10n.disallowSubaddressing, l10n.copySubaddress},
      hidden: {l10n.allowSubaddressing},
    );
    await robots.commonRobot().selectContextMenuItemByName(l10n.copySubaddress);
    await mailboxMenuRobot.assertion.expectClipboardText(_folderSubaddress);
  }

  Future<void> _expectNoSubaddressingActionOn(
    AbstractMailboxMenuRobot mailboxMenuRobot,
    AppLocalizations l10n,
    String mailboxName,
  ) async {
    await mailboxMenuRobot.navigation.longPressMailbox(
      mailboxMenuRobot.mailboxItemByExactName(mailboxName),
    );
    await mailboxMenuRobot.assertion.expectContextMenuActions(
      shown: {l10n.newSubfolder},
      hidden: {
        l10n.allowSubaddressing,
        l10n.disallowSubaddressing,
        l10n.copySubaddress,
      },
    );
  }
}
