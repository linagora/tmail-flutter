import '../../base/base_test_scenario.dart';
import '../../mixin/collapsed_threads_scenario_mixin.dart';
import '../../models/provisioning_threads.dart';
import '../../utils/wait_for_mailbox_ready.dart';

class LoadMoreAfterNewEmailInShortFolderScenario extends BaseTestScenario
    with CollapsedThreadsScenarioMixin {
  const LoadMoreAfterNewEmailInShortFolderScenario(super.$, super.robots);

  static const _listedCount = 3;

  @override
  String get threadSubjectPrefix => 'lm-short-new';

  @override
  Future<void> runTestLogic() async {
    await waitForMailboxReady();
    await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    try {
      final listed = await _provisionThreads(
        List.generate(_listedCount, (i) => i + 1),
        newest: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      );
      await waitForEmailState(listed.state);
      await reloadFolder();
      await robots.threadRobot().assertion.expectLoadMoreButtonHidden();

      final arrived = await _provisionThreads(
        [_listedCount + 1],
        newest: DateTime.now().toUtc(),
      );
      await waitForEmailState(arrived.state);
      await waitForLoadMoreIdle();

      await robots.threadRobot().assertion.expectLoadMoreButtonHidden();
    } finally {
      await threadProvisioner.deleteProvisionedThreads(threadSubjectPrefix);
    }
  }

  Future<CreatedThreads> _provisionThreads(
    List<int> threadNumbers, {
    required DateTime newest,
  }) {
    return threadProvisioner.provision(
      ProvisioningThreads(
        subjectPrefix: threadSubjectPrefix,
        threadNumbers: threadNumbers,
        repliesPerThread: 1,
        newest: newest,
        seen: false,
      ),
    );
  }
}
