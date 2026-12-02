import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';

class CloseThreadDetailWithEscapeInEmailBodyScenario extends BaseTestScenario {
  const CloseThreadDetailWithEscapeInEmailBodyScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const subject = 'close thread detail with escape in body';
    final threadRobot = robots.threadRobot();
    final keyboardRobot = robots.hardwareKeyboardRobot()!;

    await robots.commonRobot().provisionEmail([
      ProvisioningEmail(
        toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
        subject: subject,
        content: 'click here before pressing escape',
      ),
    ], requestReadReceipt: false);

    await threadRobot.openEmailWithSubject(subject);
    await threadRobot.assertion.expectThreadDetailOpened();

    // Moves the page focus into the mail body iframe.
    await robots.emailRobot().body!.tapInsideBody();
    await keyboardRobot.pressKey('Escape');

    await threadRobot.assertion.expectThreadDetailClosed();
  }
}
