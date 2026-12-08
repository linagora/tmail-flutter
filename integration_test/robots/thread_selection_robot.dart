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
  Future<void> selectEmailWithSubject(String subject) => selectEmailsWithSubjects([subject]);

  // Loops until all are selected together: a rebuild or layout shift can drop an earlier selection.
  @override
  Future<void> selectEmailsWithSubjects(List<String> subjects) {
    var attempt = 0;
    var lastMissing = subjects.length + 1;
    return waitForCondition(
      () async {
        await $.pumpAndTrySettle(timeout: const Duration(seconds: 2));
        // Checked before pressing: a second press on a selected tile unselects it.
        final missing = subjects.where((subject) => !_isEmailSelected(subject)).toList();
        if (missing.isEmpty) return true;
        if (missing.length >= lastMissing) logSelectionMiss(missing, attempt);
        lastMissing = missing.length;
        attempt++;
        await pressToSelect(missing.first);
        return false;
      },
      reason: 'Emails $subjects were not all selected',
    );
  }

  @protected
  Future<void> pressToSelect(String subject) => $(subject).longPress();

  // Web renders a different EmailTileBuilder class, so the web robot overrides this.
  @protected
  List<PresentationEmail> tileEmails() => $(EmailTileBuilder)
      .evaluate()
      .map((element) => (element.widget as EmailTileBuilder).presentationEmail)
      .toList();

  // debugPrint, not dart:developer log: the web console log must show why a press did not select.
  @protected
  void logSelectionMiss(List<String> missing, int attempt) {
    final emails = tileEmails();
    debugPrintSynchronously(
      '[SELECT MISS] missing=$missing attempt=$attempt '
      'subjectTexts=${$(missing.first).evaluate().length} tiles=${emails.length} '
      'selected=${emails.where((email) => email.isSelected).map((email) => email.subject).toList()}',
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
