import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_team_folder_provisioner.dart';

class TeamFolderSubaddressingAsMemberScenario extends BaseTestScenario {
  const TeamFolderSubaddressingAsMemberScenario(super.$, super.robots);

  static const _teamMailboxName = 'bob-guests';
  static const _folderName = 'Minutes';

  @override
  Future<void> runTestLogic() async {
    final l10n = AppLocalizations();
    final mailboxMenuRobot = robots.mailboxMenuRobot();

    await JmapTeamFolderProvisioner().create(
      teamMailboxEmail: '$_teamMailboxName@example.com',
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
    await mailboxMenuRobot.navigation.longPressMailbox(
      mailboxMenuRobot.mailboxItemByExactName(_folderName),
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
