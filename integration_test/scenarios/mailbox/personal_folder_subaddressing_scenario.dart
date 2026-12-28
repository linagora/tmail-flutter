import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_personal_folder_provisioner.dart';

class PersonalFolderSubaddressingScenario extends BaseTestScenario {
  const PersonalFolderSubaddressingScenario(super.$, super.robots);

  static const _folderName = 'Công việc';
  static const _folderSubaddress = '<bob+C%C3%B4ng%20vi%E1%BB%87c@example.com>';

  @override
  Future<void> runTestLogic() async {
    final l10n = AppLocalizations();
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    final folder = mailboxMenuRobot.mailboxItemByExactName(_folderName);

    await JmapPersonalFolderProvisioner().create(_folderName);
    await robots.commonRobot().refreshMailboxesUntilShown(_folderName);
    await robots.threadRobot().openMailbox();
    await mailboxMenuRobot.navigation.scrollToMailbox(folder);

    await mailboxMenuRobot.navigation.longPressMailbox(folder);
    await robots.commonRobot().selectContextMenuItemByName(l10n.allowSubaddressing);
    await mailboxMenuRobot.assertion.expectTextShown(_folderSubaddress);
    await mailboxMenuRobot.folder.confirmAllowSubaddressing();
    await mailboxMenuRobot.assertion.expectSubaddressingAllowed(_folderName);

    await mailboxMenuRobot.navigation.longPressMailbox(folder);
    await robots.commonRobot().selectContextMenuItemByName(l10n.copySubaddress);
    await mailboxMenuRobot.assertion.expectClipboardText(_folderSubaddress);
  }
}
