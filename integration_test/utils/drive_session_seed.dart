import 'package:get/get.dart';
import 'package:model/oidc/oidc_configuration.dart';
import 'package:model/oidc/token_id.dart';
import 'package:model/oidc/token_oidc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/auto_sign_in_via_deep_link_interactor.dart';
import 'package:tmail_ui_user/features/login/data/network/config/oidc_constant.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/preferences_setting_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/save_to_drive_config.dart';

import 'drive_it_agent.dart';

/// Stores what an OIDC login and the Save to Drive toggle leave behind, so the app
/// mounts signed in. Call before the app mounts.
Future<void> seedDriveSession() async {
  final session = await DriveItAgent().session();
  final token = TokenOIDC(
    session['access_token']! as String,
    TokenId(session['id_token']! as String),
    session['refresh_token']! as String,
    expiredTime: DateTime.now().add(Duration(seconds: session['expires_in']! as int)),
  );
  final signIn = await Get.find<AutoSignInViaDeepLinkInteractor>().execute(
    baseUri: Uri.parse('https://jmap.twake.local'),
    tokenOIDC: token,
    oidcConfiguration: OIDCConfiguration(
      authority: 'https://auth.twake.local',
      clientId: OIDCConstant.mobileOidcClientId,
      scopes: OIDCConstant.oidcScope,
      ssoConfirmed: true,
    ),
  ).last;
  signIn.fold((failure) => throw StateError('Unable to seed the session: $failure'), (_) {});
  await PreferencesSettingManager(await SharedPreferences.getInstance())
      .savePreferences(SaveToDriveConfig(isEnabled: true));
}
