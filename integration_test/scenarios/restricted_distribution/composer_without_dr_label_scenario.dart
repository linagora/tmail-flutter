import '../../base/base_test_scenario.dart';

/// An account without the dr label is not offered the option in the composer.
class ComposerWithoutDrLabelScenario extends BaseTestScenario {
  const ComposerWithoutDrLabelScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final composerRobot = robots.composerRobot();

    await robots.commonRobot().waitForMailboxReady();
    await robots.threadRobot().openComposer();
    await composerRobot.expectComposerViewVisible();

    await composerRobot.restrictedDistribution.openMoreMenu();
    await composerRobot.restrictedDistribution.expectOptionHidden();
    await composerRobot.restrictedDistribution.expectChipHidden();
  }
}
