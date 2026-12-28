import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';

class RestrictedEmailHidesForwardingScenario extends BaseTestScenario {
  const RestrictedEmailHidesForwardingScenario(super.$, super.robots);

  static const _subject = 'Board minutes for the next quarter';
  static const _provisioner = RestrictedDistributionProvisioner();

  @override
  Future<void> prepare() async {
    await super.prepare();
    await _provisioner.enableFor(const String.fromEnvironment('USERNAME'));
  }

  @override
  Future<void> runTestLogic() async {
    final threadRobot = robots.threadRobot();
    final emailRobot = robots.emailRobot();

    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: _subject,
          content: 'Please keep these minutes inside the board.',
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await _provisioner.restrictEmails([_subject]);
    await robots.commonRobot().refreshEmailList();
    await $.pumpAndSettle();

    await threadRobot.openEmailWithSubject(_subject);
    await emailRobot.assertion.expectRestrictedDistributionBannerAboveSubject();
    await emailRobot.assertion.expectForwardButtonHidden();

    await emailRobot.openMoreActionsMenu();
    await emailRobot.assertion.expectEditAsNewHiddenInMoreMenu();
  }
}
