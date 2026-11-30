import 'package:get/get.dart';
import 'package:model/email/mark_star_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/thread/domain/state/mark_as_star_multiple_email_state.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../robots/abstract/abstract_thread_robot.dart';
import '../../utils/wait_for_view_state.dart';

/// The toast text for a given count is covered by
/// `app_localizations_star_toast_test.dart`. Here the count the toast is built
/// from is asserted on the view state, subscribed before the tap: the toast
/// itself lives 3s and can be gone before a finder polls for it.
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
    await _selectEmails(threadRobot, subjects);
    final starred = _waitForStarSuccess(MarkStarAction.markStar, subjects.length);
    await threadRobot.selection.tapStarSelectedEmails();
    await starred;

    await _selectEmails(threadRobot, subjects);
    final unstarred = _waitForStarSuccess(MarkStarAction.unMarkStar, subjects.length);
    await threadRobot.selection.tapUnstarSelectedEmails();
    await unstarred;
  }

  Future<void> _waitForStarSuccess(MarkStarAction action, int count) {
    return waitForViewState(
      Get.find<MailboxDashBoardController>(),
      ViewStateExpectation(
        matcher: (state) =>
            state is MarkAsStarMultipleEmailAllSuccess &&
            state.markStarAction == action &&
            state.countMarkStarSuccess == count,
        failureMatcher: (state) =>
            state is MarkAsStarMultipleEmailAllFailure && state.markStarAction == action,
        description: 'MarkAsStarMultipleEmailAllSuccess($action, $count)',
      ),
    );
  }

  Future<void> _selectEmails(AbstractThreadRobot threadRobot, List<String> subjects) async {
    for (final subject in subjects) {
      await threadRobot.selection.selectEmailWithSubject(subject);
    }
  }
}
