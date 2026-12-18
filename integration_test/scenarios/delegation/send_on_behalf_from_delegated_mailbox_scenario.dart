import 'package:model/email/prefix_email_address.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/delegation_standalone_scenario_mixin.dart';
import '../../utils/jmap/jmap_inbox_sender_reader.dart';
import '../../utils/send_and_wait_for_completion.dart';

/// Bob has alice's mailbox delegated and may send as her (reset-server seed). He sends once on her behalf, then as her.
class SendOnBehalfFromDelegatedMailboxScenario extends BaseTestScenario
    with DelegationStandaloneScenarioMixin {
  const SendOnBehalfFromDelegatedMailboxScenario(super.$, super.robots);

  static const _ownAddress = DelegationStandaloneScenarioMixin.ownAddress;
  // Unique per run so a mail left by an earlier run on a backend without reset is never matched.
  static final _runId = DateTime.now().millisecondsSinceEpoch;
  static final _onBehalfSubject = 'Sent on behalf $_runId';
  static final _asOwnerSubject = 'Sent as the owner $_runId';

  @override
  Future<void> runTestLogic() async {
    final sendOnBehalf = robots.composerRobot().sendOnBehalf;

    await robots.commonRobot().waitForMailboxReady();
    await switchToOwnerMailbox();

    await _openComposer();
    await sendOnBehalf.setSendOnBehalf(true);
    await sendOnBehalf.assertion.expectSentBy(_ownAddress);
    await _sendToMyself(_onBehalfSubject);

    // The choice is kept for alice's mailbox, so the next composer starts on her behalf.
    await _openComposer();
    await sendOnBehalf.assertion.expectSentBy(_ownAddress);
    await sendOnBehalf.setSendOnBehalf(false);
    await sendOnBehalf.assertion.expectNoSentBy();
    await _sendToMyself(_asOwnerSubject);

    await JmapInboxSenderReader().expectSender(_onBehalfSubject, _ownAddress);
    await JmapInboxSenderReader().expectSender(_asOwnerSubject, null);

    await accountSwitcher.leaveDelegatedMailbox();
    await robots.threadRobot().openEmailWithSubject(_onBehalfSubject);
    await robots.emailRobot().assertion.expectSentByLineVisible(_ownAddress);
  }

  Future<void> _openComposer() async {
    final composer = robots.composerRobot();
    await robots.threadRobot().openComposer();
    await composer.expectComposerViewVisible();
    await composer.grantContactPermission();
  }

  Future<void> _sendToMyself(String subject) async {
    final composer = robots.composerRobot();
    await composer.addRecipient(PrefixEmailAddress.to, _ownAddress);
    await composer.addSubject(subject);
    await sendAndWaitForCompletion($, composer);
    await $.pumpAndTrySettle();
  }
}
