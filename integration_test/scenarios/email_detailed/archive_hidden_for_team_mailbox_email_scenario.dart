import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/sidebar/sidebar_mailbox_item.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../robots/email_robot.dart';
import '../../utils/send_and_wait_for_completion.dart';

class ArchiveHiddenForTeamMailboxEmailScenario extends BaseTestScenario {
  const ArchiveHiddenForTeamMailboxEmailScenario(super.$, super.robots);

  static const _team = 'bob-guests';
  static const _address = '$_team@example.com';

  @override
  Future<void> runTestLogic() async {
    final subject = 'Team archive ${DateTime.now().microsecondsSinceEpoch}';
    final thread = robots.threadRobot();
    final email = EmailRobot($);
    final strings = AppLocalizations();

    await thread.openComposer();
    await _sendToTeam(subject);
    await thread.openMailbox();
    final inboxId = await _openTeamInbox();
    await thread.openEmailWithSubject(subject);
    await expectViewVisible($(#email_detailed_more_button));

    await email.tapEmailDetailedMoreButton();
    await expectViewVisible($(strings.mark_as_unread));
    expect($(strings.archiveMessage), findsNothing);
    expect($(#archiveMessage_action), findsNothing);

    await $.tester.tapAt(const Offset(8, 8));
    await $.pumpAndSettle();
    expect($(strings.mark_as_unread), findsNothing);
    await email.onTapBackButton();
    await thread.assertion.expectThreadDetailClosed();
    await expectViewVisible($(EmailTileBuilder).which<EmailTileBuilder>(
      (tile) => tile.presentationEmail.subject == subject &&
          tile.presentationEmail.mailboxIds?[inboxId] == true,
    ));
  }

  Future<void> _sendToTeam(String subject) async {
    final composer = robots.composerRobot();
    await composer.expectComposerViewVisible();
    await composer.grantContactPermission();
    await composer.addRecipient(PrefixEmailAddress.to, _address);
    await composer.addSubject(subject);
    await sendAndWaitForCompletion($, composer);
  }

  Future<MailboxId> _openTeamInbox() async {
    final menu = robots.mailboxMenuRobot();
    await menu.navigation.scrollToMailbox(menu.mailboxItemByExactName(_team));
    await menu.navigation.tapMailbox(menu.mailboxItemByName(_team));
    final inbox = $(SidebarMailboxItem).which<SidebarMailboxItem>((row) {
      final mailbox = row.mailboxNode.item;
      return mailbox.namespace?.value == '$teamMailboxNamespacePrefix$_address]' &&
          mailbox.name?.name == 'INBOX';
    });
    await menu.navigation.scrollToMailbox(inbox);
    final inboxId = $.tester.widget<SidebarMailboxItem>(inbox).mailboxNode.item.id;
    await menu.navigation.openFolder(inbox);
    return inboxId;
  }
}
