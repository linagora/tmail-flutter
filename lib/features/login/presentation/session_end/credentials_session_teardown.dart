import 'package:get/get.dart';
import 'package:model/account/authentication_type.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';

/// Drops the credentials from both interceptors, then deletes the stored ones.
class CredentialsSessionTeardown implements SessionTeardownHandler {
  const CredentialsSessionTeardown();

  @override
  String get name => 'credentials';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.credentials;

  @override
  Future<void> onTeardown() async {
    final interceptors = Get.find<AuthorizationInterceptors>();
    // Read before clear() flips it to none.
    final wasAuthenticatedWithOidc =
        interceptors.authenticationType == AuthenticationType.oidc;
    interceptors.clear();
    Get.find<AuthorizationInterceptors>(tag: BindingTag.isolateTag).clear();

    final result = wasAuthenticatedWithOidc
        ? await Get.find<DeleteAuthorityOidcInteractor>().execute()
        : await Get.find<DeleteCredentialInteractor>().execute();
    // Thrown so the registry logs the credentials left on disk.
    result.fold((failure) => throw failure, (_) {});
  }
}
