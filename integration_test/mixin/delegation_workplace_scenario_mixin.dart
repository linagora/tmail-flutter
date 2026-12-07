
import '../base/base_test_scenario.dart';
import '../robots/web/web_workplace_account_switcher_robot.dart';
import '../utils/twake_workplace_simulator.dart';

/// Shared Workplace web setup for T-08 account-switcher scenarios.
mixin DelegationWorkplaceScenarioMixin on BaseTestScenario {
  static const ownerAddress = 'alice@example.com';
  static const ownAddress = 'bob@example.com';

  WebWorkplaceAccountSwitcherRobot get workplaceSwitcher =>
      WebWorkplaceAccountSwitcherRobot($);

  @override
  Future<void> execute() async {
    // Before the seeded login opens the dashboard, which checks once whether
    // it runs inside Twake Workplace.
    simulateTwakeWorkplace();
    await super.execute();
  }

}
