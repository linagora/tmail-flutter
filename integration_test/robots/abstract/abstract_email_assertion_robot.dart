abstract class AbstractEmailAssertionRobot {
  Future<void> expectLabelPickerVisible();
  Future<void> expectLabelShownOnEmailSubject(String labelDisplayName);
  /// The reading view names [senderEmail] as the writer of a team mailbox email.
  Future<void> expectSentByLineVisible(String senderEmail);
  Future<void> expectRestrictedDistributionBannerVisible();
  Future<void> expectRestrictedDistributionBannerAboveSubject();
  /// Waits for the open email, then checks it shows no restricted distribution banner.
  Future<void> expectRestrictedDistributionBannerHidden();
  /// Waits for Reply, then checks Forward is not offered next to it.
  Future<void> expectForwardButtonHidden();
  Future<void> expectForwardButtonVisible();
  /// Waits for the open more menu, then checks it does not offer Edit as new.
  Future<void> expectEditAsNewHiddenInMoreMenu();
  Future<void> expectLabelPickerOffersOnly(List<String> labelDisplayNames);
  Future<void> expectLabelRemovableOnEmailSubject(String labelDisplayName);
  Future<void> expectLabelNotRemovableOnEmailSubject(String labelDisplayName);
}
