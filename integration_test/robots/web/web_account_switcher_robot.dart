import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_icon.dart';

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
      await waitForCondition(() => !_isProfileAvatar, reason: 'avatar turned into the account switcher');
      await $(const ValueKey(UiKeys.userAvatar)).tap();
      await $.pumpAndTrySettle();
    }
    expect(isMenuOpen, isTrue, reason: 'account menu opens from the avatar');
  }

  static const _openMenuAttempts = 3;

  bool get _isProfileAvatar => find
      .byWidgetPredicate((widget) => widget is ProfileSettingIcon && widget.key == const ValueKey(UiKeys.userAvatar))
      .evaluate()
      .isNotEmpty;

  /// Taps ✕ on the Viewing banner.
  @override
  Future<void> leaveDelegatedMailbox() async {
    await $(const ValueKey(UiKeys.viewingOwnerBannerDismiss)).tap();
    await $.pumpAndTrySettle();
  }
}
