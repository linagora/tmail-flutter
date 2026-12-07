import '../../base/base_test_scenario.dart';

class RenamePersonalFolderWithEnterScenario extends BaseTestScenario {
  const RenamePersonalFolderWithEnterScenario(super.$, super.robots);

  static const _folderName = 'enter rename folder';
  static const _renamedFolderName = 'enter renamed folder';

  @override
  Future<void> runTestLogic() async {
    final threadRobot = robots.threadRobot();
    final mailboxMenuRobot = robots.mailboxMenuRobot();

    await threadRobot.openMailbox();
    await mailboxMenuRobot.folder.tapAddNewFolderButton();
    await mailboxMenuRobot.folder.enterNewFolderName(_folderName);
    await mailboxMenuRobot.folder.confirmCreateNewFolder();

    await threadRobot.openMailbox();
    await mailboxMenuRobot.navigation.longPressMailbox(mailboxMenuRobot.mailboxItemByExactName(_folderName));
    await mailboxMenuRobot.folder.tapRenameMailbox();
    await mailboxMenuRobot.folder.enterRenameSubFolderName(_renamedFolderName);
    await mailboxMenuRobot.folder.submitRenameSubFolderWithEnter();

    await threadRobot.openMailboxUnlessOpen();
    await mailboxMenuRobot.assertion.expectMailboxVisible(mailboxMenuRobot.mailboxItemByExactName(_renamedFolderName));
  }
}
