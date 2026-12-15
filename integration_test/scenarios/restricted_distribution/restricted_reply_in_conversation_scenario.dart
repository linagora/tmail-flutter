import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/collapsed_threads_scenario_mixin.dart';
import '../../models/provisioning_threads.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';

class RestrictedReplyInConversationScenario extends BaseTestScenario with CollapsedThreadsScenarioMixin {
  const RestrictedReplyInConversationScenario(super.$, super.robots);

  static const _provisioner = RestrictedDistributionProvisioner();

  @override
  String get threadSubjectPrefix => 'dr-conversation';

  String get _replySubject => 'Re: $threadSubjectPrefix 1';

  @override
  Future<void> prepare() async {
    await super.prepare();
    await _provisioner.enableFor(const String.fromEnvironment('USERNAME'));
  }

  @override
  Future<void> runTestLogic() => runWithCollapsedThreads(() async {
    await threadProvisioner.provision(
      ProvisioningThreads(
        subjectPrefix: threadSubjectPrefix,
        threadNumbers: const [1],
        repliesPerThread: 2,
        newest: DateTime.now().toUtc(),
      ),
    );
    await _provisioner.restrictEmails([_replySubject]);
    await reloadFolder();
    await _toggleThreadDetail(switchedOn: true);
    await _expectOnlyTheRestrictedMessageGuarded();
    await robots.emailRobot().onTapBackButton();
    await _toggleThreadDetail(switchedOn: false);
  });

  // The thread detail reads this setting when it starts, so it is switched through Settings.
  Future<void> _toggleThreadDetail({required bool switchedOn}) async {
    final settingsRobot = robots.settingsRobot();
    final thread = AppLocalizations().thread;
    await robots.mailboxMenuRobot().openSetting();
    await settingsRobot.openSettingsDetail(AccountMenuItem.preferences);
    await settingsRobot.preferencesRobot.togglePreferenceOption(thread);
    await settingsRobot.preferencesRobot.expectPreferenceOption(thread, switchedOn: switchedOn);
    await settingsRobot.closeSettingsFromDetail();
  }

  Future<void> _expectOnlyTheRestrictedMessageGuarded() async {
    final emailRobot = robots.emailRobot();

    await robots.threadRobot().openEmailWithSubject(_replySubject);
    await emailRobot.assertion.expectRestrictedDistributionBannerVisible();
    await emailRobot.assertion.expectForwardButtonHidden();

    await emailRobot.expandCollapsedMessage();
    await emailRobot.assertion.expectForwardButtonVisible();
    await emailRobot.assertion.expectRestrictedDistributionBannerHidden();
  }
}
