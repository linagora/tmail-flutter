import 'package:uuid/uuid.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_personal_folder_provisioner.dart';

class KeepRenamedFolderOnCountsRefreshScenario extends BaseTestScenario {
  const KeepRenamedFolderOnCountsRefreshScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final runId = const Uuid().v4().substring(0, 8);
    final folderName = 'Old $runId';
    final renamedFolderName = 'New $runId';
    final threadRobot = robots.threadRobot();
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    final folderProvisioner = JmapPersonalFolderProvisioner();

    final folderId = await folderProvisioner.create(folderName);
    await threadRobot.openMailbox();
    await mailboxMenuRobot.assertion.expectMailboxVisible(
      mailboxMenuRobot.mailboxItemByExactName(folderName),
    );

    await folderProvisioner.rename(folderId, renamedFolderName);
    final renamedFolder = mailboxMenuRobot.mailboxItemByExactName(renamedFolderName);
    await mailboxMenuRobot.assertion.expectMailboxVisible(renamedFolder);

    await folderProvisioner.addUnreadEmail(folderId, subject: 'counts only $runId');
    await mailboxMenuRobot.assertion.expectMailboxUnreadCount(renamedFolder, 1);
    await mailboxMenuRobot.assertion.expectSubfolderNotExist(
      mailboxMenuRobot.mailboxItemByExactName(folderName),
    );
  }
}
