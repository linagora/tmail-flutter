import 'package:get/get.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart';

import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import '../abstract/abstract_network_robot.dart';

class MobileNetworkRobot implements AbstractNetworkRobot {
  const MobileNetworkRobot(this.$);

  final PatrolIntegrationTester $;

  bool get _appSeesNetwork =>
      Get.find<NetworkConnectionController>().isNetworkConnectionAvailable();

  @override
  Future<void> goOffline() async {
    await $.platformAutomator.mobile.disableWifi();
    await $.platformAutomator.mobile.disableCellular();
    await waitForCondition(
      () => !_appSeesNetwork,
      timeout: TestTimeouts.long,
      reason: 'app reports the network as gone',
    );
  }

  @override
  Future<void> goOnline() async {
    await $.platformAutomator.mobile.enableWifi();
    await $.platformAutomator.mobile.enableCellular();
    await waitForCondition(
      () => _appSeesNetwork,
      timeout: TestTimeouts.long,
      reason: 'app reports the network as back',
    );
  }
}
