/// Sending from a team mailbox identity.
abstract class AbstractComposerTeamSenderRobot {
  /// Selects the composer identity named [identityName].
  Future<void> selectIdentity(String identityName);

  /// Toggles "Send anonymously" from the composer more-options menu.
  Future<void> toggleSendAnonymously();
}
