import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';
import '../../robots/email_robot.dart';
import '../../utils/jmap/jmap_sent_email_reader.dart';
import '../../utils/send_and_wait_for_completion.dart';

/// Shared steps of the composer scenarios run on an account with the dr label.
mixin RestrictedDistributionComposerMixin on BaseTestScenario {
  static const _headerName = 'X-Twake-Restricted-Distribution';

  Future<void> enableRestrictedDistribution() =>
      const RestrictedDistributionProvisioner().enableFor(const String.fromEnvironment('USERNAME'));

  Future<void> openComposerTo(String subject) async {
    final composerRobot = robots.composerRobot();
    await robots.commonRobot().waitForMailboxReady();
    await robots.threadRobot().openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    await composerRobot.recipient.enterRecipient(
      PrefixEmailAddress.to,
      const String.fromEnvironment('BASIC_AUTH_EMAIL'),
    );
    await composerRobot.addSubject(subject);
  }

  /// Puts a restricted email in the Inbox and opens a reply to it.
  Future<void> openReplyToRestrictedEmail(String subject) async {
    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: subject,
          content: 'Please keep this inside the company.',
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await const RestrictedDistributionProvisioner().restrictEmails([subject]);
    await robots.commonRobot().refreshEmailList();
    await $.pumpAndSettle();

    await robots.threadRobot().openEmailWithSubject(subject);
    await robots.emailRobot().assertion.expectRestrictedDistributionBannerVisible();
    await EmailRobot($).onTapReplyEmail();
    await robots.composerRobot().expectComposerViewVisible();
    await robots.composerRobot().grantContactPermission();
  }

  Future<void> expectStoredCopyRestricted(Email email) async {
    expect(
      email.keywords?.containsKey(KeyWordIdentifier(RestrictedDistribution.keyword)) ?? false,
      isTrue,
      reason: 'dr keyword of the stored message',
    );
    expect(_restrictionHeaderOf(email), RestrictedDistribution.headerValue);
  }

  Future<void> toggleRestrictedDistribution() async {
    final restrictedDistribution = robots.composerRobot().restrictedDistribution;
    await restrictedDistribution.openMoreMenu();
    await restrictedDistribution.tapRestrictedDistributionOption();
  }

  Future<void> send() => sendAndWaitForCompletion($, robots.composerRobot());

  Future<void> expectSentCopyRestricted(String subject, {required bool isRestricted}) async {
    final sent = await const JmapSentEmailReader().read(subject);
    expect(
      sent.keywords?.containsKey(KeyWordIdentifier(RestrictedDistribution.keyword)) ?? false,
      isRestricted,
      reason: 'dr keyword of the Sent copy',
    );
    expect(_restrictionHeaderOf(sent), isRestricted ? RestrictedDistribution.headerValue : isNull);
  }

  String? _restrictionHeaderOf(Email email) => email.headers
      ?.where((header) => header.name.toLowerCase() == _headerName.toLowerCase())
      .map((header) => header.value.trim())
      .firstOrNull;
}
