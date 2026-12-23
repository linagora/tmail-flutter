import 'package:flutter/widgets.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/recent_item_tile_widget.dart';
import 'package:tmail_ui_user/features/login/domain/model/recent_login_username.dart';

import '../../utils/test_timeouts.dart';
import '../login_robot.dart';

class OidcAccount {
  const OidcAccount({required this.email, required this.username, required this.password});

  final String email;
  final String username;
  final String password;
}

/// What the login is expected to show, given what ran before it.
class OidcLoginPlan {
  /// First login of a test: Chrome and the app data are fresh.
  const OidcLoginPlan.first()
      : loginForm = true,
        suggestion = false;

  /// Login after a sign-out: Chrome keeps the SSO session, the email is a recent username.
  const OidcLoginPlan.afterSignOut()
      : loginForm = false,
        suggestion = true;

  final bool loginForm;
  final bool suggestion;
}

/// Chrome is prepared by scripts/drive-integration-test/chrome-reset.sh: no first-run,
/// sign-in or notification prompt, and no LemonLDAP session from an earlier test.
class MobileOidcLoginRobot extends LoginRobot {
  MobileOidcLoginRobot(super.$);

  static final _usernameField = Selector(resourceId: 'userfield');
  static final _passwordField = Selector(resourceId: 'passwordfield');
  static final _submitButton = Selector(textContains: 'Connect');
  static final _logoutPrompt = Selector(
    textContains: 'Do you want to logout',
    pkg: 'com.android.chrome',
  );

  Future<void> loginWithOidc(OidcAccount account, OidcLoginPlan plan) async {
    // After a sign-out the app already shows the email form.
    if (!$(#dns_lookup_input_form).exists) await tapOnUseCompanyServer();
    await enterEmail(account.email);
    if (plan.suggestion) {
      // The recent-username overlay swallows the first tap on Next: pick it instead.
      await $(RecentItemTileWidget<RecentLoginUsername>).$(account.email).tap();
    }
    await tapOnNextButton();
    // The SRV answer comes from plaintext DNS, so the app asks before using the server.
    await $(const Key('confirm_discovered_server_dialog'))
        .waitUntilVisible(timeout: TestTimeouts.short);
    await $(appLocalizations.continueAction).tap();

    if (plan.loginForm) await _submitCredentials(account);
    await $(const ValueKey(UiKeys.mobileMailboxMenuButton))
        .waitUntilVisible(timeout: TestTimeouts.long);
  }

  Future<void> _submitCredentials(OidcAccount account) async {
    final mobile = $.platform.mobile;
    await mobile.enterText(
      _usernameField,
      text: account.username,
      timeout: TestTimeouts.native,
      keyboardBehavior: KeyboardBehavior.alternative, // showAndDismiss sends Back and closes the Custom Tab
    );
    await mobile.enterText(
      _passwordField,
      text: account.password,
      timeout: TestTimeouts.native,
      keyboardBehavior: KeyboardBehavior.alternative,
    );
    await mobile.tap(_submitButton, timeout: TestTimeouts.native);
  }

  Future<void> waitForWelcomePage() =>
      $(appLocalizations.useCompanyServer).waitUntilVisible(timeout: TestTimeouts.long);

  /// The portal never redirects after the sign-out (#5037): close the tab like a user.
  Future<void> closeSignOutTab() async {
    await $.platform.mobile.waitUntilVisible(_logoutPrompt, timeout: TestTimeouts.native);
    await $.platform.android.pressBack();
    await $(#dns_lookup_input_form).waitUntilVisible(timeout: TestTimeouts.long);
  }
}
