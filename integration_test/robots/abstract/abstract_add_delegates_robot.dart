abstract class AbstractAddDelegatesRobot {
  Future<void> openFromEmptyCard();

  Future<void> enterDelegateAddress(String address);

  Future<void> typeDelegateAddress(String address);

  Future<void> tapSubmit();
}
