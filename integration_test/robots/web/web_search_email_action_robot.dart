import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/search/email/presentation/notifier/search_email_presentation_notifier.dart';
import 'package:tmail_ui_user/features/thread/domain/state/move_multiple_email_to_mailbox_state.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/email_selection_action_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/web_tablet_body_email_item_widget.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

import '../../utils/wait_for_condition.dart';
import '../search_email_action_robot.dart';

class WebSearchEmailActionRobot extends SearchEmailActionRobot {
  WebSearchEmailActionRobot(super.$);

  VoidCallback? _stopActionLogs;
  Stopwatch? _actionClock;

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
    _logSearchState('before ${type.name}');
    // Results land after the tap; log them until the next action or teardown.
    _stopActionLogs?.call();
    _actionClock = Stopwatch()..start();
    final dashboard = Get.find<MailboxDashBoardController>();
    final dashboardSubscription = dashboard.viewState.stream
        .listen((state) => _logActionResult(type, state));
    final listSubscription = dashboard.emailsInCurrentMailbox.listen(
      (_) => _logSearchState('dashboard list after ${type.name}'),
    );
    final searchSubscription = appProviderContainer.listen(
      searchEmailPresentationProvider,
      (_, __) => _logSearchState('changed after ${type.name}'),
    );
    _stopActionLogs = () {
      dashboardSubscription.cancel();
      listSubscription.cancel();
      searchSubscription.close();
    };
    addTearDown(_stopActionLogs!);
    onTap();
    await $.pump();
  }

  // debugPrint, not dart:developer log: app logs do not reach the CI console.
  // Never throws: a failing log must not fail the scenario.
  void _logSearchState(String phase) {
    try {
      final search = appProviderContainer.read(searchEmailPresentationProvider);
      final emails = search.listResultSearch
          .map((email) => '${email.id?.id.value}:${email.subject}'
              ':selected=${email.isSelected}:read=${email.hasRead}'
              ':folder=${email.mailboxContain?.name?.name}')
          .toList();
      final searchRunning = Get.find<MailboxDashBoardController>()
          .searchController
          .isSearchEmailRunning;
      final dashboardEmails = Get.find<MailboxDashBoardController>()
          .emailsInCurrentMailbox
          .map((email) => '${email.id?.id.value}'
              ':folder=${email.mailboxContain?.name?.name}')
          .toList();
      debugPrintSynchronously(
        '[SEARCH ACTION $phase] t=${_actionClock?.elapsedMilliseconds}ms '
        'dashboardEmails=$dashboardEmails searchMode=${search.selectionMode} '
        'searchRunning=$searchRunning emails=$emails',
      );
    } catch (error) {
      debugPrintSynchronously('[SEARCH ACTION $phase] log failed: $error');
    }
  }

  void _logActionResult(
    EmailSelectionActionType type,
    Either<Failure, Success> state,
  ) {
    try {
      final value = state.fold<Object>((failure) => failure, (success) => success);
      final detail = value is MoveMultipleEmailToMailboxAllSuccess
          ? ' moved=${value.movedListEmailId.map((id) => id.id.value).toList()}'
              ' to=${value.destinationMailboxId.id.value}'
          : '';
      debugPrintSynchronously(
        '[SEARCH ACTION ${type.name} state] t=${_actionClock?.elapsedMilliseconds}ms '
        '${value.runtimeType}$detail',
      );
    } catch (error) {
      debugPrintSynchronously('[SEARCH ACTION ${type.name} state] log failed: $error');
    }
  }
}
