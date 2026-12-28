import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view_web.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';
import '../../robots/web/web_composer_controller_finder.dart';

class RestrictedEmailListMenuAndShortcutScenario extends BaseTestScenario {
  const RestrictedEmailListMenuAndShortcutScenario(super.$, super.robots);

  static const _subject = 'Quarterly plan draft for the board';
  static const _provisioner = RestrictedDistributionProvisioner();
  // Mail view shortcuts are debounced by 300 ms, so 'f' must leave that window before 'r' is pressed or 'r' would swallow it.
  static const _shortcutSettleDelay = Duration(seconds: 1);

  @override
  Future<void> prepare() async {
    await super.prepare();
    await _provisioner.enableFor(const String.fromEnvironment('USERNAME'));
  }

  @override
  Future<void> runTestLogic() async {
    final threadRobot = robots.threadRobot();
    final emailRobot = robots.emailRobot();
    final composerRobot = robots.composerRobot();
    final keyboardRobot = robots.hardwareKeyboardRobot()!;

    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: _subject,
          content: 'Draft numbers for the board only.',
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await _provisioner.restrictEmails([_subject]);
    await robots.commonRobot().refreshEmailList();
    await $.pumpAndSettle();

    await threadRobot.hoverMenu!.openMoreActionsMenuOfEmail(_subject);
    await emailRobot.assertion.expectEditAsNewHiddenInMoreMenu();
    await threadRobot.hoverMenu!.closeMoreActionsMenu();

    await threadRobot.openEmailWithSubject(_subject);
    await emailRobot.assertion.expectRestrictedDistributionBannerVisible();
    await keyboardRobot.pressKey('f');
    await $.pump(_shortcutSettleDelay);
    await composerRobot.expectComposerViewAbsent();

    // Reply stays allowed, so this proves the key reached the mail view.
    await keyboardRobot.pressKey('r');
    await composerRobot.expectComposerViewVisible();
    // A forward composer opened late by 'f' would show up next to the reply.
    expect($(ComposerView), findsOneWidget);
    expect(
      findWebComposerController($)?.composerArguments.value?.emailActionType,
      EmailActionType.reply,
    );
  }
}
