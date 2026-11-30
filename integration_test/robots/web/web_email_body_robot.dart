import 'package:patrol/patrol.dart';

import '../../base/core_robot.dart';
import '../abstract/abstract_email_body_robot.dart';

class WebEmailBodyRobot extends CoreRobot implements AbstractEmailBodyRobot {
  WebEmailBodyRobot(PatrolIntegrationTester $) : super($);

  @override
  Future<void> tapInsideBody() async {
    await $.platformAutomator.web.tap(
      WebSelector(cssOrXpath: 'body'),
      iframeSelector: WebSelector(cssOrXpath: 'iframe'),
    );
    await $.pumpAndTrySettle();
  }
}
