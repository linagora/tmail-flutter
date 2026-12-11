import 'package:patrol/patrol.dart';

import '../robots/abstract/abstract_hardware_keyboard_robot.dart';
import '../robots/abstract/abstract_network_robot.dart';
import '../robots/mobile/mobile_network_robot.dart';
import '../robots/abstract/abstract_common_robot.dart';
import '../robots/abstract/abstract_account_switcher_robot.dart';
import '../robots/abstract/abstract_settings_robot.dart';
import '../robots/mobile/mobile_account_switcher_robot.dart';
import '../robots/mobile/mobile_common_robot.dart';
import '../robots/abstract/abstract_app_grid_robot.dart';
import '../robots/abstract/abstract_composer_robot.dart';
import '../robots/abstract/abstract_email_rules_setting_robot.dart';
import '../robots/abstract/abstract_email_robot.dart';
import '../robots/abstract/abstract_login_robot.dart';
import '../robots/abstract/abstract_mailbox_menu_robot.dart';
import '../robots/abstract/abstract_rules_filter_creator_robot.dart';
import '../robots/abstract/abstract_search_robot.dart';
import '../robots/abstract/abstract_thread_robot.dart';
import '../robots/mobile/mobile_app_grid_robot.dart';
import '../robots/mobile/mobile_composer_robot.dart';
import '../robots/mobile/mobile_email_rules_setting_robot.dart';
import '../robots/mobile/mobile_email_robot.dart';
import '../robots/mobile/mobile_login_robot.dart';
import '../robots/mobile/mobile_mailbox_menu_robot.dart';
import '../robots/mobile/mobile_rules_filter_creator_robot.dart';
import '../robots/mobile/mobile_search_robot.dart';
import '../robots/mobile/mobile_settings_robot.dart';
import '../robots/mobile/mobile_thread_robot.dart';
import 'robot_factory.dart';

class MobileRobotFactory implements RobotFactory {
  final PatrolIntegrationTester $;

  MobileRobotFactory(this.$);

  @override
  AbstractCommonRobot commonRobot() => MobileCommonRobot($);

  @override
  AbstractLoginRobot loginRobot() => MobileLoginRobot($);

  @override
  AbstractThreadRobot threadRobot() => MobileThreadRobot($);

  @override
  AbstractComposerRobot composerRobot() => MobileComposerRobot($);

  @override
  AbstractAppGridRobot appGridRobot() => MobileAppGridRobot($);

  @override
  AbstractMailboxMenuRobot mailboxMenuRobot() => MobileMailboxMenuRobot($);

  @override
  AbstractRulesFilterCreatorRobot rulesFilterCreatorRobot() => MobileRulesFilterCreatorRobot($);

  @override
  AbstractEmailRulesSettingRobot emailRulesSettingRobot() => MobileEmailRulesSettingRobot($);

  @override
  AbstractEmailRobot emailRobot() => MobileEmailRobot($);
  
  @override
  AbstractSearchRobot searchRobot() => MobileSearchRobot($);
  
  @override
  AbstractAccountSwitcherRobot accountSwitcherRobot() => MobileAccountSwitcherRobot($);

  @override
  AbstractSettingsRobot settingsRobot() => MobileSettingsRobot($);

  @override
  AbstractHardwareKeyboardRobot? hardwareKeyboardRobot() => null;

  @override
  AbstractNetworkRobot networkRobot() => MobileNetworkRobot($);
}
