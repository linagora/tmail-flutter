import 'package:patrol/patrol.dart';

import '../robots/abstract/abstract_hardware_keyboard_robot.dart';
import '../robots/abstract/abstract_common_robot.dart';
import '../robots/abstract/abstract_account_switcher_robot.dart';
import '../robots/abstract/abstract_settings_robot.dart';
import '../robots/web/web_account_switcher_robot.dart';
import '../robots/web/web_common_robot.dart';
import '../robots/web/web_email_robot.dart';
import '../robots/abstract/abstract_app_grid_robot.dart';
import '../robots/abstract/abstract_composer_robot.dart';
import '../robots/abstract/abstract_email_rules_setting_robot.dart';
import '../robots/abstract/abstract_email_robot.dart';
import '../robots/abstract/abstract_login_robot.dart';
import '../robots/abstract/abstract_mailbox_menu_robot.dart';
import '../robots/abstract/abstract_rules_filter_creator_robot.dart';
import '../robots/abstract/abstract_search_robot.dart';
import '../robots/abstract/abstract_thread_robot.dart';
import '../robots/web/web_app_grid_robot.dart';
import '../robots/web/web_composer_robot.dart';
import '../robots/web/web_email_rules_setting_robot.dart';
import '../robots/web/web_login_robot.dart';
import '../robots/web/web_mailbox_menu_robot.dart';
import '../robots/web/web_rules_filter_creator_robot.dart';
import '../robots/web/web_search_robot.dart';
import '../robots/web/web_settings_robot.dart';
import '../robots/web/web_thread_robot.dart';
import '../robots/web/web_hardware_keyboard_robot.dart';
import '../robots/abstract/abstract_identity_reload_robot.dart';
import '../robots/web/web_identity_reload_robot.dart';
import 'robot_factory.dart';

class WebRobotFactory implements RobotFactory {
  final PatrolIntegrationTester $;

  WebRobotFactory(this.$);

  @override
  AbstractCommonRobot commonRobot() => WebCommonRobot($);

  @override
  AbstractLoginRobot loginRobot() => WebLoginRobot($);

  @override
  AbstractThreadRobot threadRobot() => WebThreadRobot($);

  @override
  AbstractComposerRobot composerRobot() => WebComposerRobot($);

  @override
  AbstractAppGridRobot appGridRobot() => WebAppGridRobot($);

  @override
  AbstractMailboxMenuRobot mailboxMenuRobot() => WebMailboxMenuRobot($);

  @override
  AbstractRulesFilterCreatorRobot rulesFilterCreatorRobot() => WebRulesFilterCreatorRobot($);

  @override
  AbstractEmailRulesSettingRobot emailRulesSettingRobot() => WebEmailRulesSettingRobot($);

  @override
  AbstractEmailRobot emailRobot() => WebEmailRobot($);

  @override
  AbstractSearchRobot searchRobot() => WebSearchRobot($);

  @override
  AbstractAccountSwitcherRobot accountSwitcherRobot() => WebAccountSwitcherRobot($);

  @override
  AbstractSettingsRobot settingsRobot() => WebSettingsRobot($);

  @override
  AbstractHardwareKeyboardRobot hardwareKeyboardRobot() =>
      WebHardwareKeyboardRobot($);

  @override
  AbstractIdentityReloadRobot identityReloadRobot() =>
      WebIdentityReloadRobot($);
}
