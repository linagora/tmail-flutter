import 'package:core/presentation/views/html_viewer/html_content_viewer_on_web_widget.dart';
import 'package:core/presentation/views/html_viewer/html_content_viewer_widget.dart';
import 'package:core/utils/platform_info.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_view_back_button.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../models/provisioning_email.dart';
import '../../robots/email_robot.dart';
import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import 'memory_leak_scenario.dart';

/// Opens and closes more distinct emails than the loaded-email cache keeps.
class OpenCloseManyEmailsMemoryScenario extends MemoryLeakScenario {
  const OpenCloseManyEmailsMemoryScenario(super.$, super.robots);

  static const _user = String.fromEnvironment('BASIC_AUTH_EMAIL');
  static const _emailCount = 25;

  @override
  String get caseId => 'open_close_many_emails';

  // About 60 KB of HTML, the size of a common newsletter.
  String _content(int index) => List.filled(
        600,
        '<p style="color:#333">Paragraph $index with filler text to reach a newsletter size.</p>',
      ).join();

  @override
  Future<void> runCycle(MemoryCycle cycle) async {
    for (var i = 0; i < _emailCount; i++) {
      // Sent right before it is opened, so it is the newest tile and needs no scrolling.
      final subject = 'Memory many emails ${cycle.name} $i';
      await robots.commonRobot().provisionEmail(
        [ProvisioningEmail(toEmail: _user, subject: subject, content: _content(i))],
        requestReadReceipt: false,
      );
      await _openAndClose(subject);
    }
  }

  Future<void> _openAndClose(String subject) async {
    await robots.threadRobot().openEmailWithSubject(subject);
    await waitForCondition(
      () =>
          $(HtmlContentViewer).evaluate().isNotEmpty ||
          $(HtmlContentViewerOnWeb).evaluate().isNotEmpty,
      timeout: TestTimeouts.long,
      reason: 'The opened email should render its HTML body',
    );
    await $.pumpAndTrySettle(duration: const Duration(seconds: 1));
    await _leaveEmail();
  }

  /// Closes the email with its back button; a web side pane without one is
  /// closed by switching folder and coming back.
  Future<void> _leaveEmail() async {
    if (PlatformInfo.isMobile || $(EmailViewBackButton).exists) {
      await EmailRobot($).onTapBackButton();
      return;
    }
    final l10n = AppLocalizations();
    final menu = robots.mailboxMenuRobot();
    for (final folder in [l10n.sentMailboxDisplayName, l10n.inboxMailboxDisplayName]) {
      await menu.navigation.openFolder(menu.mailboxItemByName(folder));
    }
  }
}
