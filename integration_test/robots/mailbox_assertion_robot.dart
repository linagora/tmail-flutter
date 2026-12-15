import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/widget/context_menu/context_menu_dialog_item.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/sidebar/sidebar_mailbox_item.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/sidebar/sidebar_label_item.dart';

import '../base/core_robot.dart';
import '../utils/test_timeouts.dart';
import '../utils/wait_for_condition.dart';
import '../utils/wait_for_mailbox_ready.dart';
import 'abstract/abstract_mailbox_assertion_robot.dart';

typedef _MailboxMatcher = bool Function(PresentationMailbox mailbox);

class MailboxAssertionRobot extends CoreRobot implements AbstractMailboxAssertionRobot {
  MailboxAssertionRobot(super.$);

  @protected
  Type get contextMenuItemType => ContextMenuDialogItem;

  @override
  Future<void> expectMailboxVisible(PatrolFinder finder) async {
    await waitForCondition(() async => finder.evaluate().isNotEmpty);
    expect(finder, findsWidgets);
  }

  @override
  Future<void> expectSubfolderNotExist(PatrolFinder finder) async {
    await waitForCondition(() => !finder.exists);
  }

  @override
  Future<void> expectPersonalInboxSelected() async {
    await waitForMailboxReady();
    final selectedMailbox =
        getBinding<MailboxDashBoardController>()?.selectedMailbox.value;

    expect(selectedMailbox?.isPersonal, isTrue);
    expect(selectedMailbox?.role, PresentationMailbox.roleInbox);
  }

  @override
  Future<void> expectTeamMailboxCollapsed(String teamMailboxEmail) async {
    final teamMailboxRoot = _teamMailboxItem(
      teamMailboxEmail,
      (mailbox) => mailbox.isTeamMailboxRoot,
    );
    await waitForCondition(() => teamMailboxRoot.evaluate().isNotEmpty);

    expect(teamMailboxRoot, findsOneWidget);
    expect(
      _teamMailboxItem(
        teamMailboxEmail,
        (mailbox) => mailbox.isChildOfTeamMailboxes,
      ),
      findsNothing,
    );
  }

  @override
  Future<void> expectTeamMailboxChildVisible(
    String teamMailboxEmail,
    String childName,
  ) async {
    final teamMailboxChild = _teamMailboxItem(
      teamMailboxEmail,
      (mailbox) =>
          mailbox.isChildOfTeamMailboxes && mailbox.name?.name == childName,
    );
    await waitForCondition(() => teamMailboxChild.evaluate().isNotEmpty);

    expect(teamMailboxChild, findsOneWidget);
  }

  PatrolFinder _teamMailboxItem(
    String teamMailboxEmail,
    _MailboxMatcher matches,
  ) {
    final namespace = Namespace('$teamMailboxNamespacePrefix$teamMailboxEmail]');
    return $(SidebarMailboxItem).which<SidebarMailboxItem>((item) {
      final mailbox = item.mailboxNode.item;
      return mailbox.namespace == namespace && matches(mailbox);
    });
  }

  @override
  Future<void> expectMailboxSelected(PatrolFinder mailbox) async {
    final selectedMailbox = mailbox.which<SidebarMailboxItem>(
      (w) => w.mailboxNodeSelected?.id == w.mailboxNode.item.id,
    );
    await waitForCondition(() => selectedMailbox.exists);
  }

  /// The count follows the server push, which lands a moment after the email is added.
  @override
  Future<void> expectMailboxUnreadCount(PatrolFinder mailbox, int count) async {
    final mailboxWithCount = mailbox.$('$count');
    await waitForCondition(
      () => mailboxWithCount.exists,
      reason: 'Mailbox $mailbox does not show $count unread emails',
    );
  }

  @override
  Future<void> expectLabelSelected(PatrolFinder label) async {
    final selectedLabel = label.which<SidebarLabelItem>((w) => w.isSelected);
    await waitForCondition(
      () async {
        await $.pump();
        return getBinding<MailboxDashBoardController>()?.isDrawerOpen == true
            && $(Drawer).visible;
      },
      timeout: TestTimeouts.short,
      reason: 'Mailbox drawer was not shown',
    );
    await label.scrollTo(
      scrollDirection: AxisDirection.down,
      view: $(Drawer).$(Scrollable).first,
      settlePolicy: SettlePolicy.noSettle,
    );
    await waitForCondition(
      () async {
        await $.pump();
        return selectedLabel.exists;
      },
      timeout: TestTimeouts.medium,
      reason: 'Label was not selected: $label',
    );
  }

  @override
  Future<void> expectContextMenuActions({
    Set<String> shown = const {},
    Set<String> hidden = const {},
  }) async {
    final items = $(contextMenuItemType);
    await waitForCondition(() => items.exists, reason: 'Context menu was not shown');
    for (final action in shown) {
      await waitForCondition(
        () => items.$(action).exists,
        reason: 'Context menu has no "$action"',
      );
    }
    for (final action in hidden) {
      expect(items.$(action), findsNothing, reason: 'Context menu has "$action"');
    }
  }

  @override
  Future<void> expectTextShown(String text) async {
    await waitForCondition(
      () => $(find.textContaining(text)).exists,
      reason: '"$text" was not shown',
    );
  }

  @override
  Future<void> expectClipboardText(String text) async {
    await waitForCondition(
      () async => (await Clipboard.getData(Clipboard.kTextPlain))?.text == text,
      reason: 'Clipboard does not hold "$text"',
    );
  }

  /// The folder state follows the server push, which lands a moment after the update succeeds.
  @override
  Future<void> expectSubaddressingAllowed(String folderName) async {
    await waitForCondition(
      () => $(SidebarMailboxItem)
          .which<SidebarMailboxItem>(
            (item) =>
                item.mailboxNode.item.name?.name == folderName &&
                item.mailboxNode.item.isSubaddressingAllowed,
          )
          .exists,
      reason: 'Subaddressing of "$folderName" was not allowed',
    );
  }

  @override
  Future<void> expectLabelActionsOffered(PatrolFinder label) async {
    expect(await _hasLabelActions(label), isTrue);
  }

  @override
  Future<void> expectLabelActionsNotOffered(PatrolFinder label) async {
    expect(await _hasLabelActions(label), isFalse);
  }

  // Desktop shows the actions as a hover button, touch layouts on long press.
  Future<bool> _hasLabelActions(PatrolFinder label) async {
    await waitForCondition(() => label.evaluate().isNotEmpty);
    final row = $.tester.widget<LinagoraSidebarItem>(label.$(LinagoraSidebarItem));
    final longPress = label.$(GestureDetector).which<GestureDetector>(
      (detector) => detector.onLongPress != null,
    );
    return row.hoverTrailing != null || longPress.evaluate().isNotEmpty;
  }
}
