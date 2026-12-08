import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';

import '../../utils/wait_for_condition.dart';
import '../account_switcher_robot.dart';
import 'web_account_switcher_assertion_robot.dart';

/// Web stand-alone avatar menu.
class WebAccountSwitcherRobot extends AccountSwitcherRobot {
  WebAccountSwitcherRobot(PatrolIntegrationTester $)
      : super($, WebAccountSwitcherAssertionRobot($));

  @override
  PatrolFinder get menu => $(LinagoraAccountSwitcher.menuKey);

  @override
  Future<void> openMenu() async {
    for (var attempt = 0; attempt < _openMenuAttempts && !isMenuOpen; attempt++) {
      // A tap landing before the avatar turns into the switcher opens the profile menu instead.
      await waitForCondition(() => _accountSwitcher.evaluate().isNotEmpty, reason: 'avatar turned into the account switcher');
      await _accountSwitcher.tap();
      await $.pumpAndTrySettle();
    }
    expect(isMenuOpen, isTrue, reason: 'account menu opens from the avatar');
  }

  static const _openMenuAttempts = 3;

  PatrolFinder get _accountSwitcher => $(find.byWidgetPredicate(
        (widget) => widget is LinagoraAccountSwitcher && widget.key == const ValueKey(UiKeys.userAvatar),
      ));

  /// Taps ✕ on the Viewing banner.
  @override
  Future<void> leaveDelegatedMailbox() async {
    await $(const ValueKey(UiKeys.viewingOwnerBannerDismiss)).tap();
    await $.pumpAndTrySettle();
  }
}
