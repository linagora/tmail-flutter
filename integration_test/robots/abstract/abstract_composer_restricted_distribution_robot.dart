/// The "Restricted distribution" option of the composer.
abstract class AbstractComposerRestrictedDistributionRobot {
  Future<void> openMoreMenu();

  Future<void> tapRestrictedDistributionOption();

  Future<void> expectOptionHidden();

  Future<void> expectChipVisible();

  Future<void> expectChipHidden();

  /// The chip gives the reason and the To field takes no new recipient.
  Future<void> expectRestrictionRequired();

  /// Taps the option in the open More menu and checks it stays on, without Save as template.
  Future<void> expectOptionLocked();
}
