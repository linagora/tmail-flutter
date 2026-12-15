/// The "Restricted distribution" option of the composer.
abstract class AbstractComposerRestrictedDistributionRobot {
  Future<void> openMoreMenu();

  Future<void> tapRestrictedDistributionOption();

  Future<void> expectOptionHidden();

  Future<void> expectChipVisible();

  Future<void> expectChipHidden();
}
