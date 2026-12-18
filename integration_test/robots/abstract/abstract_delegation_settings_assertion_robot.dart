abstract class AbstractDelegationSettingsAssertionRobot {
  Future<void> expectDelegatedToMeListed(String ownerAddress);

  Future<void> expectNothingDelegatedToMe();

  Future<void> expectNoOneHasAccessToMyMailbox();

  Future<void> expectMyDelegatesListed(List<String> delegateAddresses);

  Future<void> expectAddDelegatesSubmitEnabled(bool isEnabled);

  /// Waits until "Send as me" of [delegateAddress] shows [sendAs] and can be changed again.
  Future<void> expectDelegateSendAs(String delegateAddress, {required bool sendAs});
}
