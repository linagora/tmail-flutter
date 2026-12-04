import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../../base/base_test_scenario.dart';
import '../../../robots/abstract/abstract_identity_reload_robot.dart';
import '../../../robots/profiles_robot.dart';

class RestoreIdentityDraftAfterReloadScenario extends BaseTestScenario {
  const RestoreIdentityDraftAfterReloadScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    const identityName = 'reloadeddraft';
    final reloadRobot = robots.identityReloadRobot()!;

    await robots.commonRobot().waitForMailboxReady();
    await robots.mailboxMenuRobot().openSetting();
    await robots.settingsRobot().openSettingsDetail(AccountMenuItem.profiles);
    await expectViewVisible($(#create_new_identity_button));
    await ProfilesRobot($).tapCreateNewIdentityButton();
    await expectViewVisible($(#save_identity_button));
    await $.pumpAndTrySettle();
    await reloadRobot.waitForFormLoaded();

    await reloadRobot.enterName(identityName);
    final email =
        reloadRobot.pickAlternativeEmail() ?? reloadRobot.selectedEmail;

    reloadRobot.dispatchPageHide();
    await reloadRobot.waitForDraftSaved();

    await _stepRestoreDraft(reloadRobot);
    await _expectRestoredDraft(reloadRobot, identityName, email);
    await reloadRobot.discardRestoredDraft();
  }

  Future<void> _stepRestoreDraft(
    AbstractIdentityReloadRobot reloadRobot,
  ) async {
    await reloadRobot.closeCreatorKeepingDraft();
    reloadRobot.expectDraftSaved();
    reloadRobot.restoreFromCache();
    await reloadRobot.expectRestoredCreatorVisible();
  }

  Future<void> _expectRestoredDraft(
    AbstractIdentityReloadRobot reloadRobot,
    String name,
    String email,
  ) async {
    await reloadRobot.expectRestoredName(name);
    await reloadRobot.expectRestoredEmail(email);
  }
}
