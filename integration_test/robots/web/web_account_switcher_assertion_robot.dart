import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../utils/test_timeouts.dart';
import '../../utils/wait_for_condition.dart';
import '../account_switcher_assertion_robot.dart';

/// Web stand-alone avatar menu and its Viewing banner.
class WebAccountSwitcherAssertionRobot extends AccountSwitcherAssertionRobot {
  WebAccountSwitcherAssertionRobot(super.$);

  @override
  Future<void> expectSwitcherInactive() async {
    await $.pumpAndTrySettle();
    // Mailbox chrome must be up so findsNothing is not vacuously true.
    await $(const ValueKey(UiKeys.userAvatar)).waitUntilVisible();
    expect(
      find.byKey(const ValueKey(UiKeys.viewingOwnerBanner)),
      findsNothing,
    );
    expect(
      find.byKey(LinagoraAccountSwitcher.menuKey),
      findsNothing,
    );
  }

  /// The session lists the owner a frame before the avatar rebuilds into the switcher, and a tap in between opens the plain menu.
  @override
  Future<void> expectOffers(String ownerAddress) async {
    await super.expectOffers(ownerAddress);
    await waitForCondition(
      () => find.byKey(const ValueKey(UiKeys.userAvatar)).evaluate().any(
            (element) => element.widget is LinagoraAccountSwitcher,
          ),
      reason: 'avatar rebuilt into the account switcher',
    );
  }

  @override
  Future<void> expectViewing(String ownerAddress) async {
    final label = AppLocalizations().viewingOwnerMailbox(ownerAddress);
    // The banner stays behind the input blocker until the switch loads, which is slow right after sign-in on a busy runner.
    await waitSwitchIdleOn(ownerAddress, timeout: TestTimeouts.long);
    await $(const ValueKey(UiKeys.viewingOwnerBanner)).waitUntilVisible();
    await $(label).waitUntilVisible();
  }
}
