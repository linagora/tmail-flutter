import 'package:tmail_ui_user/features/thread/presentation/model/email_selection_action_type.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_thread_selection_robot.dart';

class ThreadSelectionRobot extends CoreRobot implements AbstractThreadSelectionRobot {
  ThreadSelectionRobot(super.$);

  @override
  Future<void> selectEmailWithSubject(String subject) => waitForCondition(() async {
        await $(subject).longPress();
        return $(#moreAction_selected_email_button).exists;
      });

  @override
  Future<void> tapStarSelectedEmails() =>
      _tapMoreAction(EmailSelectionActionType.markAsStarred);

  @override
  Future<void> tapUnstarSelectedEmails() =>
      _tapMoreAction(EmailSelectionActionType.unMarkAsStarred);

  Future<void> _tapMoreAction(EmailSelectionActionType action) async {
    await $(#moreAction_selected_email_button).tap();
    await $.pumpAndTrySettle();
    await $(Symbol('${action.name}_action')).tap();
    await $.pumpAndTrySettle();
  }
}
