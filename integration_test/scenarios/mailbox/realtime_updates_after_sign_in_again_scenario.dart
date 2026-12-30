import 'package:get/get.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/sidebar/sidebar_mailbox_item.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/controller/web_socket_controller.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../utils/jmap/jmap_email_flags_updater.dart';
import '../../utils/jmap/jmap_personal_folder_provisioner.dart';
import '../../utils/wait_for_condition.dart';
import '../../utils/wait_for_mailbox_ready.dart';

/// Signs out and in again in the same page, then changes the Inbox from another client
/// and expects the app to follow without a refresh. Web only: its sign out lands on the
/// credentials form.
class RealtimeUpdatesAfterSignInAgainScenario extends BaseTestScenario {
  const RealtimeUpdatesAfterSignInAgainScenario(super.$, super.robots);

  static const _username = String.fromEnvironment('USERNAME');
  static const _email = String.fromEnvironment('BASIC_AUTH_EMAIL');
  static const _password = String.fromEnvironment('PASSWORD');

  @override
  Future<void> runTestLogic() async {
    await waitForMailboxReady();

    await _signOut();
    await _signIn('not-the-password');
    await _expectSignInRefused();
    await _signIn(_password);
    await _expectLiveUpdates('after the first sign in again');

    await _signOut();
    await _signIn(_password);
    await _expectLiveUpdates('after the second sign in again');
  }

  Future<void> _signOut() async {
    final mailboxMenu = robots.mailboxMenuRobot();
    await mailboxMenu.tapSignOut();
    await mailboxMenu.confirmSignOut();
  }

  Future<void> _signIn(String password) => robots.loginRobot().loginWithBasicAuth(
        username: _username,
        hostUrl: '',
        email: _email,
        password: password,
      );

  Future<void> _expectSignInRefused() => waitForCondition(
        () async {
          await $.pump();
          return $(#loginSubmitForm).exists &&
              !$(AppLocalizations().loginInputCredentialMessage).exists;
        },
        reason: 'Wrong password was not refused',
      );

  Future<void> _expectLiveUpdates(String subject) async {
    await waitForMailboxReady();
    // A change made before the socket is open is never pushed.
    await waitForCondition(() => WebSocketController.instance.isSocketOpen);

    final inbox = $(SidebarMailboxItem).which<SidebarMailboxItem>(
      (item) => item.mailboxNode.item.role == PresentationMailbox.roleInbox,
    );
    await JmapPersonalFolderProvisioner().addUnreadEmail(
      Get.find<MailboxDashBoardController>()
          .mapDefaultMailboxIdByRole[PresentationMailbox.roleInbox]!,
      subject: subject,
    );
    await expectViewVisible($(subject));
    await robots.mailboxMenuRobot().assertion.expectMailboxUnreadCount(inbox, 1);

    await JmapEmailFlagsUpdater().update(subjects: [subject], isRead: true);
    await waitForCondition(
      () async {
        await $.pump();
        return !inbox.$('1').exists;
      },
      reason: 'The Inbox counter did not go back down',
    );
  }
}
