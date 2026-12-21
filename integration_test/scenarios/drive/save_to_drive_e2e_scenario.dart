import 'dart:io';

import 'package:core/presentation/views/button/multi_click_widget.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_scenario.dart';
import '../../extensions/patrol_file_extensions.dart';
import '../../factories/robot_factory.dart';
import '../../mixin/scenario_utils_mixin.dart';
import '../../models/provisioning_email.dart';
import '../../robots/drive/mobile_oidc_login_robot.dart';
import '../../robots/email_robot.dart';
import '../../robots/drive/save_to_drive_robot.dart';
import '../../utils/drive_it_agent.dart';
import '../../utils/drive_session_seed.dart';
import '../../utils/jmap/jmap_saved_keyword.dart';
import '../../utils/test_timeouts.dart';

abstract class SaveToDriveE2eScenario extends BaseScenario with ScenarioUtilsMixin {
  SaveToDriveE2eScenario(super.$, this.robots) {
    addTearDown(
      () => DriveItAgent().verify(
        [..._driveExpectations, 'DRIVE_IT_EXPECT_TOTAL|${_driveExpectations.length}'],
        savesToDrive: savesToDrive,
      ),
    );
  }

  static const _email = 'user1@twake.local';
  final _driveExpectations = <String>{};

  /// False only for a scenario that never saves, so teardown accepts zero expectations.
  bool get savesToDrive => true;

  /// False to sign in through the browser and turn the preference on in Settings.
  bool get seedsSession => true;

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

  @override
  Future<void> prepare() async {
    await DriveItAgent().reset();
    if (!seedsSession) return;
    await seedDriveSession();
    // The test binding clears the lifecycle state and no browser login brings it back.
    // While it is null, WidgetsApp does not register for Android Back, which then leaves the app.
    $.tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  Future<void> setUpAccount() async {
    debugPrint('DRIVE_IT_RUN_ID=$runId');
    if (seedsSession) {
      await $(const ValueKey(UiKeys.mobileMailboxMenuButton))
          .waitUntilVisible(timeout: TestTimeouts.long);
      return;
    }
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

  String caseSubject(String caseId) => 'Drive IT $caseId $runId';

  DriveAttachment caseAttachment(String caseId) => DriveAttachment('$caseId-$runId.txt');

  /// Provisions `Drive IT <caseId> <runId>` with `<caseId>-<runId>.txt` and opens it.
  Future<DriveAttachment> openCaseEmail(String caseId) async {
    final subject = caseSubject(caseId);
    final attachment = caseAttachment(caseId);
    final file = await preparingTxtFile(subject);
    await provisionAttachments(subject, [await file.rename('${file.parent.path}/${attachment.name}')]);
    await robots.threadRobot().openEmailWithSubject(subject);
    return attachment;
  }

  /// `<caseId>-<part>-<runId>.txt` for each part, in attachment order.
  List<DriveAttachment> caseAttachments(String caseId, List<String> parts) =>
      [for (final part in parts) DriveAttachment('$caseId-$part-$runId.txt')];

  /// Provisions `Drive IT <caseId> <runId>` with one text file per part and opens it.
  Future<List<DriveAttachment>> openCaseEmailWith(String caseId, List<String> parts) async {
    final subject = caseSubject(caseId);
    final attachments = caseAttachments(caseId, parts);
    final files = <File>[];
    for (final attachment in attachments) {
      final file = await preparingTxtFile('$subject ${attachment.name}');
      files.add(await file.rename('${file.parent.path}/${attachment.name}'));
    }
    await provisionAttachments(subject, files);
    await robots.threadRobot().openEmailWithSubject(subject);
    return attachments;
  }

  /// The toast that ends a Save all run: the counts, then the cause when there is one.
  String runToast({int saved = 0, int notSaved = 0, int notConfirmed = 0, String? cause}) {
    final labels = AppLocalizations();
    final counts = [
      if (saved > 0) labels.saveRunSaved(saved),
      if (notSaved > 0) labels.saveRunNotSaved(notSaved),
      if (notConfirmed > 0) labels.saveRunNotConfirmed(notConfirmed),
    ].join(', ');
    return cause == null ? counts : '$counts. $cause';
  }

  /// Opens an email an earlier step of the test provisioned.
  Future<DriveAttachment> reopenCaseEmail(String caseId) async {
    await robots.threadRobot().openEmailWithSubject(caseSubject(caseId));
    return caseAttachment(caseId);
  }

  /// Saves a fresh case email to Drive and leaves it open once JMAP has the keyword.
  Future<DriveAttachment> saveCase(String caseId) async {
    final attachment = await openCaseEmail(caseId);
    await driveRobot.save(attachment);
    await driveRobot.waitForSaved(attachment);
    await waitForSavedKeyword();
    return attachment;
  }

  /// A browser sign-out lands on the email form, a seeded one on the welcome page.
  Future<void> signOutAndIn() async {
    final menu = robots.mailboxMenuRobot();
    await menu.openSetting();
    await menu.tapSignOut();
    await menu.confirmSignOut();
    if (seedsSession) {
      // No SSO session: the sign-out tab closes by itself and the app shows the welcome page.
      await MobileOidcLoginRobot($).waitForWelcomePage();
      await loginWithOidc(const OidcLoginPlan.first());
    } else {
      await MobileOidcLoginRobot($).closeSignOutTab();
      await loginWithOidc(const OidcLoginPlan.afterSignOut());
    }
  }

  Future<void> backToInbox() => EmailRobot($).onTapBackButton();

  /// The IT agent checks these lines against Drive when the test ends.
  void expectDriveFile(DriveAttachment attachment, {required int count, String folder = '/Downloads/Mail'}) {
    final line = 'DRIVE_IT_EXPECT|$folder|${attachment.name}|$count';
    debugPrintSynchronously(line);
    _driveExpectations.add(line);
  }

  EmailId get _selectedEmailId => Get.find<MailboxDashBoardController>().selectedEmail.value!.id!;

  Future<void> waitForSavedKeyword() => JmapSavedKeyword().waitUntilSet(_selectedEmailId);

  Future<void> removeSavedKeyword() => JmapSavedKeyword().remove(_selectedEmailId);
}
