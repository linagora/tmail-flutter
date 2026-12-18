import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';

/// Forgets the OIDC `/userInfo` answer and the Workplace FQDN it carries.
class OidcUserInfoSessionTeardown implements SessionTeardownHandler {
  const OidcUserInfoSessionTeardown();

  @override
  String get name => 'oidcUserInfo';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.session;

  @override
  Future<void> onTeardown() async {
    getBinding<TwakeAppManager>()?.clearOidcUserInfo();
  }
}
