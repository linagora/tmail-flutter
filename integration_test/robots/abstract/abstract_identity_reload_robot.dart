abstract class AbstractIdentityReloadRobot {
  /// Waits until the identities answer has filled the open identity creator.
  /// No draft is saved before.
  Future<void> waitForFormLoaded();
  Future<void> enterName(String name);

  /// Taps the "Set default" checkbox of the open identity creator.
  Future<void> toggleSetDefault();

  /// Picks another address in the Email dropdown. Returns it, or null when the
  /// account has a single address.
  String? pickAlternativeEmail();
  String get selectedEmail;
  void dispatchPageHide();
  Future<void> waitForDraftSaved();
  void expectDraftSaved();

  /// Removes any identity draft left in the browser session.
  void clearSavedDraft();
  Future<void> closeCreatorKeepingDraft();
  Future<void> expectCreatorClosed();
  void restoreFromCache();
  Future<void> expectRestoredCreatorVisible();
  Future<void> expectRestoredName(String name);
  Future<void> expectRestoredEmail(String email);
  Future<void> expectRestoredDefault(bool isDefault);
  Future<void> saveIdentity();
  Future<void> discardRestoredDraft();
}
