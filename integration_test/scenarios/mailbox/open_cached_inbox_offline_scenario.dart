import 'package:core/presentation/state/success.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_controller.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../robots/abstract/abstract_mailbox_menu_robot.dart';
import '../../robots/abstract/abstract_thread_robot.dart';
import '../../utils/wait_for_view_state.dart';

class OpenCachedInboxOfflineScenario extends BaseTestScenario {
  const OpenCachedInboxOfflineScenario(super.$, super.robots);

  // Fewer than one page, so opening the Inbox has to ask the server for more.
  static const _cachedNames = ['one', 'two', 'three'];

  @override
  Future<void> runTestLogic() async {
    final network = robots.networkRobot()!;
    final threadRobot = robots.threadRobot();
    final mailboxMenuRobot = robots.mailboxMenuRobot();
    final appLocalizations = AppLocalizations();
    // Unique per run, so mails left by an earlier run on a reused backend never match.
    final runId = DateTime.now().microsecondsSinceEpoch;
    final cachedSubjects = [for (final name in _cachedNames) 'offline cached $name $runId'];

    await _cacheInboxEmails(threadRobot, cachedSubjects);
    await _openFolder(threadRobot, mailboxMenuRobot, appLocalizations.sentMailboxDisplayName);

    late final Future<Success> foldersReloaded;
    try {
      await network.goOffline();
      await _openFolder(threadRobot, mailboxMenuRobot, appLocalizations.inboxMailboxDisplayName);
      await threadRobot.assertion.expectEmailsWithSubjectsListed(cachedSubjects);

      await _failFolderRefresh(threadRobot, mailboxMenuRobot, appLocalizations);
      foldersReloaded = _waitForFolderReloadFromServer();
    } finally {
      // A failed step must not leave the device offline for the next test.
      await network.goOnline();
    }

    await foldersReloaded;
  }

  /// The reload answers from the cache first, then from the server: only the second success proves the server answered.
  Future<Success> _waitForFolderReloadFromServer() {
    var successes = 0;
    return waitForViewState(
      Get.find<MailboxController>(),
      ViewStateExpectation(
        matcher: (state) => state is GetAllMailboxSuccess && ++successes == 2,
        failureMatcher: (state) => state is GetAllMailboxFailure,
        description: 'GetAllMailboxSuccess from the server',
      ),
    );
  }

  Future<void> _cacheInboxEmails(AbstractThreadRobot threadRobot, List<String> subjects) async {
    const toEmail = String.fromEnvironment('BASIC_AUTH_EMAIL');
    await robots.commonRobot().provisionEmail(
      subjects
          .map((subject) => ProvisioningEmail(toEmail: toEmail, subject: subject, content: ''))
          .toList(),
    );
    await threadRobot.waitForEmailsWithSubjectsDelivered(subjects);
    // A full first page skips the network query, so the offline fallback would go untested.
    await threadRobot.assertion.expectListedEmailCountBelow(ThreadConstants.maxCountEmails);
  }

  Future<void> _openFolder(
    AbstractThreadRobot threadRobot,
    AbstractMailboxMenuRobot mailboxMenuRobot,
    String folderName,
  ) async {
    await threadRobot.openMailboxUnlessOpen();
    await mailboxMenuRobot.navigation.openFolder(mailboxMenuRobot.mailboxItemByName(folderName));
  }

  Future<void> _failFolderRefresh(
    AbstractThreadRobot threadRobot,
    AbstractMailboxMenuRobot mailboxMenuRobot,
    AppLocalizations appLocalizations,
  ) async {
    await threadRobot.openMailboxUnlessOpen();
    await mailboxMenuRobot.navigation.pullToRefreshFolders(
      mailboxMenuRobot.mailboxItemByName(appLocalizations.inboxMailboxDisplayName),
    );
    await mailboxMenuRobot.assertion.expectRetryToastVisible();
  }
}
