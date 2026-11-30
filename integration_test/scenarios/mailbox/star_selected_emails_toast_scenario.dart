import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../robots/abstract/abstract_thread_robot.dart';

class StarSelectedEmailsToastScenario extends BaseTestScenario {
  const StarSelectedEmailsToastScenario(super.$, super.robots);

  static const _firstSubject = 'star toast first';
  static const _secondSubject = 'star toast second';

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    final threadRobot = robots.threadRobot();

    await provisionEmail([
      ProvisioningEmail(toEmail: email, subject: _firstSubject, content: ''),
      ProvisioningEmail(toEmail: email, subject: _secondSubject, content: ''),
    ]);
    await $.pumpAndSettle(duration: const Duration(seconds: 2));

    await _starThenUnstar(threadRobot, [_firstSubject, _secondSubject]);
    await _starThenUnstar(threadRobot, [_firstSubject]);
  }

  Future<void> _starThenUnstar(
    AbstractThreadRobot threadRobot,
    List<String> subjects,
  ) async {
    final appLocalizations = AppLocalizations();

    await _selectEmails(threadRobot, subjects);
    await threadRobot.selection.tapStarSelectedEmails();
    await threadRobot.assertion.expectToastMessageVisible(
      appLocalizations.marked_star_multiple_item(subjects.length),
    );

    await _selectEmails(threadRobot, subjects);
    await threadRobot.selection.tapUnstarSelectedEmails();
    await threadRobot.assertion.expectToastMessageVisible(
      appLocalizations.marked_unstar_multiple_item(subjects.length),
    );
  }

  Future<void> _selectEmails(AbstractThreadRobot threadRobot, List<String> subjects) async {
    for (final subject in subjects) {
      await threadRobot.selection.selectEmailWithSubject(subject);
    }
  }
}
