abstract class AbstractEmailAssertionRobot {
  Future<void> expectLabelPickerVisible();
  Future<void> expectLabelShownOnEmailSubject(String labelDisplayName);
  /// The reading view names [senderEmail] as the writer of a team mailbox email.
  Future<void> expectSentByLineVisible(String senderEmail);
}
