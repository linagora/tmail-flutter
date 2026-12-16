abstract class AbstractAddDelegatesRobot {
  Future<void> openFromEmptyCard();

  Future<void> enterDelegateAddress(String address);

  Future<void> typeDelegateAddress(String address);

  Future<void> tapSubmit();

  /// Flips "Send as me" in the add dialog.
  Future<void> toggleSendAs();
}
