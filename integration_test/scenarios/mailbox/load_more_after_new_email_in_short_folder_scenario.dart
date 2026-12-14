import 'package:flutter_test/flutter_test.dart';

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

      // A short list cannot scroll, so a Load more turned back on is used up
      // by the auto-load before the button can be seen: catch the page request.
      var pageRequested = false;
      final loadMoreWatch = threadController.loadingMoreStatus.listen(
        (status) => pageRequested |= status.isRunning,
      );
      try {
        final arrived = await _provisionThreads(
          [_listedCount + 1],
          newest: DateTime.now().toUtc(),
        );
        await waitForEmailState(arrived.state);
        await waitForLoadMoreIdle();
      } finally {
        await loadMoreWatch.cancel();
      }

      expect(pageRequested, isFalse);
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
