import '../../base/base_test_scenario.dart';
import '../../mixin/collapsed_threads_scenario_mixin.dart';
import '../../models/provisioning_threads.dart';
import '../../utils/wait_for_mailbox_ready.dart';

class LoadMoreAfterListedEmailReadScenario extends BaseTestScenario
    with CollapsedThreadsScenarioMixin {
  const LoadMoreAfterListedEmailReadScenario(super.$, super.robots);

  // More than a page, so the fully read list overflows the screen and no auto load-more hides the button.
  static const _emailCount = 30;
  static const _readEmail = 5;

  @override
  String get threadSubjectPrefix => 'lm-read-to-end';

  @override
  Future<void> runTestLogic() async {
    await waitForMailboxReady();
    await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    try {
      final created = await threadProvisioner.provision(
        ProvisioningThreads(
          subjectPrefix: threadSubjectPrefix,
          threadNumbers: List.generate(_emailCount, (i) => i + 1),
          repliesPerThread: 1,
          newest: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          seen: false,
        ),
      );
      await waitForEmailState(created.state);
      await reloadFolder();
      await scrollUntilListStopsGrowing();
      await robots.threadRobot().assertion.expectLoadMoreButtonHidden();

      await waitForEmailState(
        await threadProvisioner.markEmailsAsRead(created.emailIds[_readEmail]!),
      );
      await waitForLoadMoreIdle();

      await robots.threadRobot().assertion.expectLoadMoreButtonHidden();
    } finally {
      await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    }
  }
}
