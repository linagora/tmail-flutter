import 'abstract_composer_sent_by_assertion_robot.dart';

/// Sending from a delegated mailbox as its owner, or on their behalf.
abstract class AbstractComposerSendOnBehalfRobot {
  AbstractComposerSentByAssertionRobot get assertion;

  /// Sets "Send on behalf" from the composer more-options menu, once the owner's rule is read.
  Future<void> setSendOnBehalf(bool onBehalf);

  /// Waits until the owner's rule is read and lets me send only on their behalf, so More offers no choice.
  Future<void> expectOnlyOnBehalf();
}
