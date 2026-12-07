import 'package:flutter/foundation.dart';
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
        if (!selected) _logSelectionMiss(subject, attempts);
        return selected;
      },
      reason: 'Email "$subject" was not selected',
    );
  }

  // debugPrint, not dart:developer log: the web console log must show why a press did not select.
  void _logSelectionMiss(String subject, int attempt) {
    final tiles = $(EmailTileBuilder).which<EmailTileBuilder>((_) => true).evaluate().length;
    final subjectTiles = $(EmailTileBuilder)
        .which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject)
        .evaluate()
        .length;
    final selectedTiles = $(EmailTileBuilder)
        .which<EmailTileBuilder>((tile) => tile.presentationEmail.isSelected)
        .evaluate()
        .length;
    debugPrintSynchronously(
      '[SELECT MISS] subject="$subject" attempt=$attempt subjectTexts=${$(subject).evaluate().length} '
      'subjectTiles=$subjectTiles tiles=$tiles selectedTiles=$selectedTiles',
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
