abstract class AbstractComposerSentByAssertionRobot {
  /// Waits until the composer names [address] on its "Sent by" line.
  Future<void> expectSentBy(String address);

  /// Waits until the "Sent by" line shows its lock, so I cannot change it.
  Future<void> expectSentByLocked();

  /// Waits until the composer shows no "Sent by" line.
  Future<void> expectNoSentBy();
}
