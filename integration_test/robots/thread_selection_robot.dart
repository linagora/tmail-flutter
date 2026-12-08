import 'package:flutter/foundation.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/email_selection_action_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_thread_selection_robot.dart';

class ThreadSelectionRobot extends CoreRobot implements AbstractThreadSelectionRobot {
  ThreadSelectionRobot(super.$);

  @override
  Future<void> selectEmailWithSubject(String subject) {
    var attempts = 0;
    return waitForCondition(
      () async {
        // Checked before pressing: a second press on a selected tile unselects it.
        if (_isEmailSelected(subject)) return true;
        attempts++;
        await $(subject).longPress();
        final selected = _isEmailSelected(subject);
        if (!selected) logSelectionMiss(subject, attempts);
        return selected;
      },
      reason: 'Email "$subject" was not selected',
    );
  }

  // Web renders a different EmailTileBuilder class, so the web robot overrides this count.
  @protected
  int countEmailTiles(bool Function(PresentationEmail email) test) => $(EmailTileBuilder)
      .which<EmailTileBuilder>((tile) => test(tile.presentationEmail))
      .evaluate()
      .length;

  // debugPrint, not dart:developer log: the web console log must show why a press did not select.
  @protected
  void logSelectionMiss(String subject, int attempt) {
    debugPrintSynchronously(
      '[SELECT MISS] subject="$subject" attempt=$attempt subjectTexts=${$(subject).evaluate().length} '
      'subjectTiles=${countEmailTiles((email) => email.subject == subject)} '
      'tiles=${countEmailTiles((_) => true)} '
      'selectedTiles=${countEmailTiles((email) => email.isSelected)}',
    );
  }

  bool _isEmailSelected(String subject) => $(EmailTileBuilder)
      .which<EmailTileBuilder>((tile) =>
          tile.presentationEmail.subject == subject && tile.presentationEmail.isSelected)
      .exists;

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
