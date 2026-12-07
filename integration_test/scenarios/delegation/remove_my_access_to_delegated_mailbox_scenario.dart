import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/delegation_standalone_scenario_mixin.dart';

/// Bob has alice's mailbox delegated (reset-server seed). Stand-alone web and the Android and iOS app.
class RemoveMyAccessToDelegatedMailboxScenario extends BaseTestScenario
    with DelegationStandaloneScenarioMixin {
  const RemoveMyAccessToDelegatedMailboxScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const ownerAddress = DelegationStandaloneScenarioMixin.ownerAddress;
    final settingsRobot = robots.settingsRobot();
    final delegationRobot = settingsRobot.delegationRobot;

    await robots.commonRobot().waitForMailboxReady();

    await robots.mailboxMenuRobot().openSetting();
    await settingsRobot.openSettingsDetail(AccountMenuItem.delegation);
    await delegationRobot.openDelegatedToMeTab();
    await delegationRobot.assertion.expectDelegatedToMeListed(ownerAddress);

    await delegationRobot.tapRemoveAccess(ownerAddress);
    await delegationRobot.confirmRemoveAccess();
    await delegationRobot.assertion.expectNothingDelegatedToMe();

    await settingsRobot.closeSettingsFromDetail();
    await robots.commonRobot().waitForMailboxReady();
    await accountSwitcher.assertion.expectNoLongerOffers(ownerAddress);
    await accountSwitcher.assertion.expectSwitcherInactive();
  }
}
