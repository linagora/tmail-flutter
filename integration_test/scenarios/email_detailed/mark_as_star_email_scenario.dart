import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_view_app_bar_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../robots/email_robot.dart';

class MarkAsStarEmailScenario extends BaseTestScenario {

  const MarkAsStarEmailScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const subject = 'Mark as star/unStar email';
    const emailUser = String.fromEnvironment('BASIC_AUTH_EMAIL');
    final threadRobot = robots.threadRobot();
    final emailRobot = EmailRobot($);

    await provisionEmail(
      [
        ProvisioningEmail(
          toEmail: emailUser,
          subject: subject,
          content: subject,
        ),
      ],
      requestReadReceipt: false,
    );
    await $.pumpAndSettle();

    await threadRobot.openEmailWithSubject(subject);
    await $.pumpAndSettle();
    await emailRobot.tapEmailDetailedMoreButton();
    await _expectEmailDetailedStarButtonVisible();

    await emailRobot.tapEmailDetailedStarButton();
    await _waitForAppBarStarButton(AppLocalizations().un_star);
    await emailRobot.tapEmailDetailedMoreButton();
    await _expectDisplayedUnStarIcon();

    await emailRobot.tapEmailDetailedUnstarButton();
    await _waitForAppBarStarButton(AppLocalizations().mark_as_starred);
    await emailRobot.tapEmailDetailedMoreButton();
    await _expectDisplayedStarIcon();
  }

  /// The more menu is built once, so open it only after the server reply
  /// has updated the email.
  Future<void> _waitForAppBarStarButton(String tooltip) async {
    await expectViewVisible(
      $(EmailViewAppBarWidget).$(find.byTooltip(tooltip)),
    );
    await $.pumpAndSettle();
  }

  Future<void> _expectEmailDetailedStarButtonVisible() async {
    await expectViewVisible($(#markAsStarred_action));
  }

  Future<void> _expectDisplayedStarIcon() async {
    await expectViewVisible($(#markAsStarred_action));
  }

  Future<void> _expectDisplayedUnStarIcon() async {
    await expectViewVisible($(#unMarkAsStarred_action));
  }
}