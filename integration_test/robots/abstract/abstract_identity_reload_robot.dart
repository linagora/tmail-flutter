abstract class AbstractIdentityReloadRobot {
  Future<void> enterName(String name);

  /// Picks another address in the Email dropdown. Returns it, or null when the
  /// account has a single address.
  String? pickAlternativeEmail();
  String get selectedEmail;
  void dispatchPageHide();
  Future<void> waitForDraftSaved();
  void expectDraftSaved();
  Future<void> closeCreatorKeepingDraft();
  Future<void> expectCreatorClosed();
  void restoreFromCache();
  Future<void> expectRestoredCreatorVisible();
  Future<void> expectRestoredName(String name);
  Future<void> expectRestoredEmail(String email);
  Future<void> discardRestoredDraft();
}
