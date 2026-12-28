import 'package:get/get.dart';
import 'package:core/utils/platform_info.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/upload/file_info.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';

import '../../base/core_robot.dart';
import '../../models/provisioning_email.dart';
import '../../utils/jmap/jmap_email_provisioner.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import '../../utils/wait_for_mailbox_ready.dart' as wait_for_mailbox_ready;

abstract class AbstractCommonRobot extends CoreRobot {
  AbstractCommonRobot(super.$);

  Future<void> waitForMailboxReady({
    Duration timeout = TestTimeouts.long,
  }) =>
      wait_for_mailbox_ready.waitForMailboxReady(timeout: timeout);

  Future<void> provisionEmail(
    List<ProvisioningEmail> provisioningEmails, {
    bool refreshEmailView = true,
    bool requestReadReceipt = true,
    Role? folderLocationRole,
  }) async {
    await waitForMailboxReady();
    await JmapEmailProvisioner().send(
      provisioningEmails,
      requestReadReceipt: requestReadReceipt,
      folderLocationRole: folderLocationRole,
    );

    if (refreshEmailView) await refreshEmailList();
  }

  // Web e2e browser storage can retain mailbox data from a preceding test.
  // A normal refresh may return that cache while the server-side provisioning
  // change is still being reconciled, so force a fresh query on web only.
  Future<void> refreshEmailList() => Get.find<ThreadController>().refreshAllEmail(
        shouldClearCache: PlatformInfo.isWeb,
      );

  /// Reloads the folders after [folderName] was created on the server behind the app's back.
  Future<void> refreshMailboxesUntilShown(String folderName) async {
    await waitForMailboxReady();
    final mailboxController = Get.find<MailboxController>();
    // refreshAllMailbox returns before the folders are fetched.
    await mailboxController.refreshAllMailbox();
    await waitForCondition(
      () => mailboxController.allMailboxes.any((mailbox) => mailbox.name?.name == folderName),
      reason: 'Folder "$folderName" was not loaded',
    );
  }

  Future<FileInfo> prepareTxtFile(String content);

  Future<void> selectContextMenuItemByName(String name);
}
