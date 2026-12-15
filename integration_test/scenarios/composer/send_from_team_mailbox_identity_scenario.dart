import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/prefix_email_address.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_identity.dart';
import '../../utils/jmap/jmap_inbox_sender_reader.dart';
import '../../utils/send_and_wait_for_completion.dart';
import '../../utils/wait_for_condition.dart';

class SendFromTeamMailboxIdentityScenario extends BaseTestScenario {
  const SendFromTeamMailboxIdentityScenario(super.$, super.robots);

  static const _email = String.fromEnvironment('BASIC_AUTH_EMAIL');
  static const _teamIdentityName = 'Guests Team';
  // Unique per run so a mail left by an earlier run on a backend without reset is never matched.
  static final _runId = DateTime.now().millisecondsSinceEpoch;
  static final _signedSubject = 'Team mailbox signed email $_runId';
  static final _anonymousSubject = 'Team mailbox anonymous email $_runId';

  @override
  Future<void> prepare() async {
    await super.prepare();
    if (_email.isEmpty) throw StateError('BASIC_AUTH_EMAIL must not be empty');
    final domain = _email.split('@').last;
    // Before the app mounts, so the first identity load already holds the team identity.
    await provisionIdentities([
      ProvisioningIdentity(
        identity: Identity(
          name: _teamIdentityName,
          email: 'bob-guests@$domain',
          sortOrder: UnsignedInt(100),
        ),
      ),
    ]);
  }

  @override
  Future<void> runTestLogic() async {
    await robots.commonRobot().waitForMailboxReady();

    await _sendFromTeamIdentity(_signedSubject);
    await _sendFromTeamIdentity(_anonymousSubject, anonymously: true);

    await _expectSender(_signedSubject, _email);
    await _expectSender(_anonymousSubject, null);

    await _openReceivedEmail(_signedSubject);
    await robots.emailRobot().assertion.expectSentByLineVisible(_email);
  }

  Future<void> _sendFromTeamIdentity(
    String subject, {
    bool anonymously = false,
  }) async {
    final composerRobot = robots.composerRobot();
    await robots.threadRobot().openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();

    await composerRobot.teamSender.selectIdentity(_teamIdentityName);
    await composerRobot.teamSender.setSendAnonymously(anonymously);

    await composerRobot.addRecipient(PrefixEmailAddress.to, _email);
    await composerRobot.addSubject(subject);
    await sendAndWaitForCompletion($, composerRobot);
    await $.pumpAndTrySettle();
  }

  Future<void> _openReceivedEmail(String subject) async {
    await robots.threadRobot().openEmailWithSubject(subject);
  }

  Future<void> _expectSender(String subject, String? senderEmail) async {
    Set<EmailAddress>? sender;
    // Delivery to the Inbox is asynchronous after the send resolves.
    await waitForCondition(
      () async {
        try {
          sender = await JmapInboxSenderReader().senderOf(subject);
          return true;
        } on StateError {
          return false;
        }
      },
      interval: const Duration(seconds: 1),
    );
    expect(
      sender?.map((address) => address.email),
      senderEmail == null ? isNull : equals([senderEmail]),
    );
  }
}
