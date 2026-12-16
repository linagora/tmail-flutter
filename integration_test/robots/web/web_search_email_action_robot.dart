import 'package:flutter/foundation.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/email_selection_action_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/web_tablet_body_email_item_widget.dart';

import '../../utils/wait_for_condition.dart';
import '../search_email_action_robot.dart';
import 'web_selection_trace.dart';

class WebSearchEmailActionRobot extends SearchEmailActionRobot {
  WebSearchEmailActionRobot(super.$);

  WebSelectionTrace? _trace;

  @override
  Future<void> markSelectedEmailsAsRead() =>
      _triggerSelectedEmailAction(EmailSelectionActionType.markAsRead);

  @override
  Future<void> archiveSelectedEmails() =>
      _triggerSelectedEmailAction(EmailSelectionActionType.archiveMessage);

  @override
  Future<void> selectEmailWithSubject(String subject) =>
      _selectEmailWithSubject(subject);

  @override
  Future<void> selectUnreadEmailWithSubject(String subject) =>
      _selectEmailWithSubject(subject, unreadOnly: true);

  Future<void> _selectEmailWithSubject(
    String subject, {
    bool unreadOnly = false,
  }) async {
    final email = emailWithSubject(subject, unreadOnly: unreadOnly);
    _trace?.stop();
    _trace = WebSelectionTrace($, subject)
      ..start()
      ..logController('before select');
    await waitForCondition(
      () async => email.evaluate().isNotEmpty,
      reason: 'Email "$subject" (unreadOnly=$unreadOnly) is listed in search results',
    );

    final tabletEmail = $(WebTabletBodyEmailItemWidget)
        .which<WebTabletBodyEmailItemWidget>(
      (view) =>
          view.presentationEmail.subject == subject &&
          (!unreadOnly || !view.presentationEmail.hasRead),
    );
    if (tabletEmail.evaluate().isNotEmpty) {
      // Tablet web selects through the avatar; its tile has no long-press handler.
      await tabletEmail
          .$(const Key(UiKeys.tabletEmailSelectionAvatar))
          .tap();
    } else {
      // Mobile web keeps the native-style long-press selection affordance.
      await email.longPress();
    }

    await waitForCondition(
      () async =>
          $(Key(
            '${EmailSelectionActionType.moreAction.name}'
            '${UiKeys.selectedEmailActionButtonSuffix}',
          )).evaluate().isNotEmpty,
      reason: 'Selection toolbar more-action button appears after selecting "$subject"',
    );
    _trace?.logController('after select');
  }

  Future<void> _triggerSelectedEmailAction(
    EmailSelectionActionType type,
  ) async {
    final actionButton = selectedEmailActionButton(type);
    await waitForCondition(
      () async => actionButton.evaluate().isNotEmpty,
      reason: 'Selected-email action ${type.name} button appears',
    );

    // In headless Chrome the responsive toolbar is rendered but not
    // hit-testable to Patrol, although its button callback is available.
    final onTap = $.tester
        .widget<TMailButtonWidget>(actionButton)
        .onTapActionCallback;
    if (onTap == null) {
      throw StateError('Selected email action ${type.name} is unavailable');
    }
    _trace?.logController('before ${type.name}');
    _logSelectedTiles('before ${type.name}');
    onTap();
    await $.pump();
    _logSelectedTiles('after ${type.name}');
    _trace?.stop();
    _trace = null;
  }

  // debugPrint, not dart:developer log: the web console log must show what the action ran on.
  // Never throws: a failing log must not fail the scenario.
  void _logSelectedTiles(String phase) {
    try {
      final dashboard = Get.find<MailboxDashBoardController>();
      final tiles = $(EmailTileBuilder).evaluate().map((element) {
        final tile = element.widget as EmailTileBuilder;
        return '${tile.presentationEmail.subject}:selected=${tile.presentationEmail.isSelected}'
            ':folder=${tile.mailboxContain?.name?.name}';
      }).toList();
      debugPrintSynchronously(
        '[SEARCH ACTION $phase] dashboardMode=${dashboard.currentSelectMode.value} '
        'listEmailSelected=${dashboard.listEmailSelected.length} tiles=$tiles',
      );
    } catch (error) {
      debugPrintSynchronously('[SEARCH ACTION $phase] log failed: $error');
    }
  }
}
