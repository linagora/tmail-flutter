import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/delegation_standalone_scenario_mixin.dart';
import '../../utils/jmap/jmap_delegate_provisioner.dart';

/// Bob types text that is not an address, an address of another domain, then an address he can add, without pressing Enter.
class AddDelegateTypedAddressScenario extends BaseTestScenario
    with DelegationStandaloneScenarioMixin {
  const AddDelegateTypedAddressScenario(super.$, super.robots);

  static const notAnAddress = 'brian';
  static const otherDomainAddress = 'brian@other.org';
  static const delegateAddress = 'brian@example.com';

  @override
  Future<void> runTestLogic() async {
    addTearDown(JmapDelegateProvisioner().removeAll);
    final settingsRobot = robots.settingsRobot();
    final delegationRobot = settingsRobot.delegationRobot;

    await robots.commonRobot().waitForMailboxReady();

    await robots.mailboxMenuRobot().openSetting();
    await settingsRobot.openSettingsDetail(AccountMenuItem.delegation);
    await delegationRobot.assertion.expectNoOneHasAccessToMyMailbox();

    await delegationRobot.addDelegates.openFromEmptyCard();
    await delegationRobot.addDelegates.typeDelegateAddress(notAnAddress);
    await delegationRobot.assertion.expectAddDelegatesSubmitEnabled(false);

    await delegationRobot.addDelegates.typeDelegateAddress(otherDomainAddress);
    await delegationRobot.assertion.expectAddDelegatesSubmitEnabled(false);

    await delegationRobot.addDelegates.typeDelegateAddress(delegateAddress);
    await delegationRobot.assertion.expectAddDelegatesSubmitEnabled(true);
    await delegationRobot.addDelegates.tapSubmit();

    await delegationRobot.assertion.expectMyDelegatesListed([delegateAddress]);
  }
}
