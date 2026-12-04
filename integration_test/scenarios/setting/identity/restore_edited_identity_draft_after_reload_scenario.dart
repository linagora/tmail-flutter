import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';

import '../../../base/base_test_scenario.dart';
import '../../../robots/abstract/abstract_identity_reload_robot.dart';
import '../../../robots/profiles_robot.dart';
import '../../../utils/jmap/jmap_identity_provisioner.dart';

class RestoreEditedIdentityDraftAfterReloadScenario extends BaseTestScenario {
  const RestoreEditedIdentityDraftAfterReloadScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final suffix = DateTime.now().millisecondsSinceEpoch;
    final defaultName = 'defaultidentity$suffix';
    final otherName = 'otheridentity$suffix';
    final reloadRobot = robots.identityReloadRobot()!;
    final profilesRobot = ProfilesRobot($);
    final imagePaths = ImagePaths();
    // Registered first so a failure midway leaves no identity, nor a changed
    // default, in the account shared by the other tests.
    addTearDown(
      () => JmapIdentityProvisioner().deleteByNames({defaultName, otherName}),
    );

    reloadRobot.clearSavedDraft();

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
    // The radio icon follows the first row of the list, so only the sort order
    // the server holds proves the default was applied before it is edited.
    await profilesRobot.waitForSortOrder(defaultName, 0);
    await profilesRobot.waitForSortOrder(otherName, 100);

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
    await profilesRobot.waitForSortOrder(defaultName, 100);
    expect(
      profilesRobot.sortOrderOf(otherName),
      100,
      reason: 'No identity should hold the default sort order after saving',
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
