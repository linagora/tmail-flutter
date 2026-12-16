import 'package:flutter_test/flutter_test.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/delegation_standalone_scenario_mixin.dart';
import '../../utils/jmap/jmap_delegate_provisioner.dart';

/// Bob has alice's mailbox delegated (reset-server seed). Alice lets him send only on her behalf.
class SentByWhenOwnerLimitsSendAsScenario extends BaseTestScenario
    with DelegationStandaloneScenarioMixin {
  const SentByWhenOwnerLimitsSendAsScenario(super.$, super.robots);

  static const _ownerPassword = 'alice';

  @override
  Future<void> runTestLogic() async {
    const ownAddress = DelegationStandaloneScenarioMixin.ownAddress;
    final owner = JmapDelegateProvisioner.signedInAs(
      DelegationStandaloneScenarioMixin.ownerAddress,
      _ownerPassword,
    );
    await owner.setSendAs(ownAddress, sendAs: false);
    addTearDown(() => owner.setSendAs(ownAddress, sendAs: true));
    final composer = robots.composerRobot();

    await robots.commonRobot().waitForMailboxReady();
    await switchToOwnerMailbox();

    await robots.threadRobot().openComposer();
    // A failed rule read falls back to the same state, so the choosable case of the send-on-behalf scenario proves the read.
    await composer.sendOnBehalf.expectOnlyOnBehalf();
    await composer.sendOnBehalf.assertion.expectSentBy(ownAddress);
    await composer.sendOnBehalf.assertion.expectSentByLocked();
    await composer.tapCloseComposer();
    await composer.expectComposerClosedDiscardingChanges();

    await accountSwitcher.leaveDelegatedMailbox();
  }
}
