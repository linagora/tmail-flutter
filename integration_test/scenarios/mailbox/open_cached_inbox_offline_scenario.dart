import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../robots/abstract/abstract_mailbox_menu_robot.dart';
import '../../robots/abstract/abstract_thread_robot.dart';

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

    try {
      await network.goOffline();
      await _openFolder(threadRobot, mailboxMenuRobot, appLocalizations.inboxMailboxDisplayName);
      await threadRobot.assertion.expectEmailsWithSubjectsListed(cachedSubjects);

      await _failFolderRefresh(threadRobot, mailboxMenuRobot, appLocalizations);
    } finally {
      // A failed step must not leave the device offline for the next test.
      await network.goOnline();
    }

    await mailboxMenuRobot.assertion.expectRetryToastGone();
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
