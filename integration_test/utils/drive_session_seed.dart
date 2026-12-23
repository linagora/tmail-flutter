import 'package:get/get.dart';
import 'package:model/account/authentication_type.dart';
import 'package:model/account/personal_account.dart';
import 'package:model/oidc/oidc_configuration.dart';
import 'package:model/oidc/token_id.dart';
import 'package:model/oidc/token_oidc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/login/data/network/config/oidc_constant.dart';
import 'package:tmail_ui_user/features/login/domain/repository/account_repository.dart';
import 'package:tmail_ui_user/features/login/domain/repository/authentication_oidc_repository.dart';
import 'package:tmail_ui_user/features/login/domain/repository/credential_repository.dart';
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
  final oidc = Get.find<AuthenticationOIDCRepository>();
  await Future.wait([
    Get.find<CredentialRepository>().saveBaseUrl(Uri.parse('https://jmap.twake.local')),
    oidc.persistTokenOIDC(token),
    oidc.persistOidcConfiguration(OIDCConfiguration(
      authority: 'https://auth.twake.local',
      clientId: OIDCConstant.mobileOidcClientId,
      scopes: OIDCConstant.oidcScope,
      ssoConfirmed: true,
    )),
  ]);
  await Get.find<AccountRepository>().setCurrentAccount(
    PersonalAccount(token.tokenIdHash, AuthenticationType.oidc, isSelected: true),
  );
  await PreferencesSettingManager(await SharedPreferences.getInstance())
      .savePreferences(SaveToDriveConfig(isEnabled: true));
}
