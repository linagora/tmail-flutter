import 'package:core/presentation/resources/image_paths.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../../base/base_test_scenario.dart';
import '../../../robots/abstract/abstract_identity_reload_robot.dart';
import '../../../robots/profiles_robot.dart';
import '../../../utils/test_timeouts.dart';
import '../../../utils/wait_for_condition.dart';

class RestoreEditedIdentityDraftAfterReloadScenario extends BaseTestScenario {
  const RestoreEditedIdentityDraftAfterReloadScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const defaultName = 'defaultidentity';
    const otherName = 'otheridentity';
    final reloadRobot = robots.identityReloadRobot()!;
    final profilesRobot = ProfilesRobot($);
    final imagePaths = ImagePaths();

    await robots.commonRobot().waitForMailboxReady();
    await robots.mailboxMenuRobot().openSetting();
    await robots.settingsRobot().openSettingsDetail(AccountMenuItem.profiles);
    await expectViewVisible($(#create_new_identity_button));
    for (final name in [otherName, defaultName]) {
      await profilesRobot.tapCreateNewIdentityButton();
      await expectViewVisible($(#save_identity_button));
      await $.pumpAndTrySettle();
      await reloadRobot.enterName(name);
      await reloadRobot.saveIdentity();
      await expectViewVisible($(name));
    }
    await $.pumpAndTrySettle();
    await profilesRobot.selectIdentityAsDefault(defaultName, imagePaths);
    await waitForCondition(
      () => profilesRobot.isIdentityDefault(defaultName, imagePaths),
      timeout: TestTimeouts.long,
      reason: 'The selected identity should become the default',
    );

    await profilesRobot.openEditIdentity(defaultName);
    await expectViewVisible($(#save_identity_button));
    await $.pumpAndTrySettle();
    await reloadRobot.expectRestoredDefault(true);
    await reloadRobot.toggleSetDefault();
    await reloadRobot.expectRestoredDefault(false);

    reloadRobot.dispatchPageHide();
    await reloadRobot.waitForDraftSaved();

    await _stepRestoreDraft(reloadRobot);
    await reloadRobot.expectRestoredDefault(false);

    await reloadRobot.saveIdentity();
    await waitForCondition(
      () =>
          profilesRobot.hasIdentityRow(defaultName) &&
          !profilesRobot.isIdentityDefault(defaultName, imagePaths),
      timeout: TestTimeouts.long,
      reason: 'The edited identity should no longer be the default',
    );
    profilesRobot.expectIdentityIsDefault(
      defaultName,
      imagePaths,
      isDefault: false,
    );
  }

  Future<void> _stepRestoreDraft(
    AbstractIdentityReloadRobot reloadRobot,
  ) async {
    await reloadRobot.closeCreatorKeepingDraft();
    reloadRobot.expectDraftSaved();
    reloadRobot.restoreFromCache();
    await reloadRobot.expectRestoredCreatorVisible();
  }
}
