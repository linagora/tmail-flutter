
import '../base/base_test_scenario.dart';
import '../robots/abstract/abstract_account_switcher_robot.dart';

/// Shared setup of the stand-alone web and the Android and iOS app account-switcher scenarios.
mixin DelegationStandaloneScenarioMixin on BaseTestScenario {
  static const ownerAddress = 'alice@example.com';
  static const ownAddress = 'bob@example.com';

  AbstractAccountSwitcherRobot get accountSwitcher =>
      robots.accountSwitcherRobot();

  /// Opens alice's mailbox from the avatar menu and waits until it is shown.
  Future<void> switchToOwnerMailbox() async {
    await accountSwitcher.openMenu();
    await accountSwitcher.selectAddressWhenMenuOpen(ownerAddress);
    await accountSwitcher.assertion.expectSwitchSettled(ownerAddress);
    await robots.commonRobot().waitForMailboxReady();
  }

}
