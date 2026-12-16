import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_delegate_provisioner.dart';

/// Bob adds brian with "Send as me" off, then lets him send as Bob from the list.
class AddDelegateOnBehalfOnlyScenario extends BaseTestScenario {
  const AddDelegateOnBehalfOnlyScenario(super.$, super.robots);

  static const delegateAddress = 'brian@example.com';

  @override
  Future<void> runTestLogic() async {
    final provisioner = JmapDelegateProvisioner();
    addTearDown(provisioner.removeAll);
    final settingsRobot = robots.settingsRobot();
    final delegationRobot = settingsRobot.delegationRobot;

    await robots.commonRobot().waitForMailboxReady();
    await robots.mailboxMenuRobot().openSetting();
    await settingsRobot.openSettingsDetail(AccountMenuItem.delegation);

    await delegationRobot.addDelegates.openFromEmptyCard();
    await delegationRobot.addDelegates.enterDelegateAddress(delegateAddress);
    await delegationRobot.addDelegates.toggleSendAs();
    await delegationRobot.addDelegates.tapSubmit();

    await delegationRobot.assertion.expectMyDelegatesListed([delegateAddress]);
    await delegationRobot.assertion.expectDelegateSendAs(delegateAddress, sendAs: false);
    expect(await provisioner.sendsAs(delegateAddress), equals(false));

    await delegationRobot.toggleDelegateSendAs(delegateAddress);
    await delegationRobot.assertion.expectDelegateSendAs(delegateAddress, sendAs: true);
    expect(await provisioner.sendsAs(delegateAddress), equals(true));
  }
}
