import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';

/// Restricted distribution is off for an account without the dr label, whatever the email keywords say.
class EmailWithDrKeywordWithoutDrLabelScenario extends BaseTestScenario {
  const EmailWithDrKeywordWithoutDrLabelScenario(super.$, super.robots);

  static const _subject = 'Team lunch on Friday';

  @override
  Future<void> runTestLogic() async {
    final threadRobot = robots.threadRobot();
    final emailRobot = robots.emailRobot();

    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: _subject,
          content: 'Meet at noon in the lobby.',
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await const RestrictedDistributionProvisioner().restrictEmails([_subject]);
    await robots.commonRobot().refreshEmailList();
    await $.pumpAndSettle();

    await threadRobot.openEmailWithSubject(_subject);
    await emailRobot.assertion.expectForwardButtonVisible();
    await emailRobot.assertion.expectRestrictedDistributionBannerHidden();
  }
}
