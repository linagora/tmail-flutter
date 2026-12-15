import 'dart:io';

import 'package:core/presentation/views/button/multi_click_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_scenario.dart';
import '../../extensions/patrol_file_extensions.dart';
import '../../factories/robot_factory.dart';
import '../../mixin/scenario_utils_mixin.dart';
import '../../models/provisioning_email.dart';
import '../../robots/drive/mobile_oidc_login_robot.dart';
import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/test_timeouts.dart';

abstract class SaveToDriveE2eScenario extends BaseScenario with ScenarioUtilsMixin {
  SaveToDriveE2eScenario(super.$, this.robots);

  static const _email = 'user1@twake.local';

  // Android Test Orchestrator starts each case in a separate process.
  final int runId = int.tryParse(const String.fromEnvironment('DRIVE_IT_RUN_ID')) ??
      DateTime.now().millisecondsSinceEpoch;

  @override
  final RobotFactory robots;

  SaveToDriveRobot get driveRobot => SaveToDriveRobot($);

  Future<void> loginWithOidc(OidcLoginPlan plan) => MobileOidcLoginRobot($).loginWithOidc(
    const OidcAccount(email: _email, username: 'user1', password: 'user1'),
    plan,
  );

  Future<void> setUpAccount() async {
    debugPrint('DRIVE_IT_RUN_ID=$runId');
    await loginWithOidc(const OidcLoginPlan.first());
    await openDrivePreference();
    await setDrivePreference(on: true);
    await robots.settingsRobot().closeSettingsFromDetail();
  }

  /// Settings > Preferences, with the hidden Save to Drive option revealed.
  Future<void> openDrivePreference() async {
    await robots.mailboxMenuRobot().openSetting();
    await robots.settingsRobot().openSettingsDetail(AccountMenuItem.preferences);
    final reveal = await $(MultiClickWidget).waitUntilVisible();
    final tapCount = reveal.evaluate().single.widget as MultiClickWidget;
    for (var tap = 0; tap < tapCount.requiredClicks; tap++) {
      await reveal.tap(settlePolicy: SettlePolicy.noSettle);
    }
  }

  Future<void> setDrivePreference({required bool on}) async {
    final title = AppLocalizations().saveToDrive;
    final preferences = robots.settingsRobot().preferencesRobot;
    await preferences.expectPreferenceOption(title, switchedOn: !on);
    await preferences.togglePreferenceOption(title);
    await preferences.expectPreferenceOption(title, switchedOn: on);
  }

  Future<void> expectDrivePreference({required bool on}) =>
      robots.settingsRobot().preferencesRobot.expectPreferenceOption(
        AppLocalizations().saveToDrive,
        switchedOn: on,
      );

  Future<File> prepareNamedTextFile(String name, String content) async {
    final file = await preparingTxtFile(content);
    return file.rename('${file.parent.path}/$name');
  }

  Future<void> provisionAttachments(String subject, List<File> files) async {
    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: _email,
          subject: subject,
          content: subject,
          fileInfos: [for (final file in files) await file.toFileInfo()],
        ),
      ],
      requestReadReceipt: false,
    );
  }

  Future<void> openEmailForLookup(String subject) async {
    final tile = $(EmailTileBuilder)
        .which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject);
    await tile.tap(visibleTimeout: TestTimeouts.long, settlePolicy: SettlePolicy.noSettle);
  }
}
