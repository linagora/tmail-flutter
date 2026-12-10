/// Sending from a team mailbox identity.
abstract class AbstractComposerTeamSenderRobot {
  /// Selects the composer identity named [identityName].
  Future<void> selectIdentity(String identityName);

  /// Sets "Send anonymously" to [anonymously] from the composer more-options menu, whatever the server default is.
  Future<void> setSendAnonymously(bool anonymously);
}
