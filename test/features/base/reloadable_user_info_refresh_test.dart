import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:mockito/mockito.dart';
import 'package:model/oidc/response/oidc_user_info.dart';
import 'package:tmail_ui_user/features/base/reloadable/reloadable_controller.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/state/get_oidc_user_info_state.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/drive_attachment_linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem_identifier.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/drive_attachment_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_attachment_enabled_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_ecosystem_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_user_info_notifier.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../fixtures/oidc_fixtures.dart';
import 'reloadable_controller_test.mocks.dart';

class _RefreshController extends ReloadableController {
  @override
  void handleReloaded(Session session) {}
}

/// An app refresh with an OIDC session: the stored token is put back on the
/// interceptors, which asks `/userInfo` again, while the dashboard reloads
/// the ecosystem. Runs on the real [TwakeAppManager] and the real provider
/// container the app mounts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockGetOidcUserInfoInteractor userInfoInteractor;
  late TwakeAppManager twakeAppManager;
  late _RefreshController controller;

  setUp(() {
    Get.testMode = true;
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    Get.put<AuthorizationInterceptors>(MockAuthorizationInterceptors());
    Get.put<AuthorizationInterceptors>(
      MockAuthorizationInterceptors(),
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(MockDynamicUrlInterceptors());
    Get.put<DeleteCredentialInteractor>(MockDeleteCredentialInteractor());
    Get.put<LogoutOidcInteractor>(MockLogoutOidcInteractor());
    Get.put<DeleteAuthorityOidcInteractor>(MockDeleteAuthorityOidcInteractor());
    Get.put<AppToast>(MockAppToast());
    Get.put<ImagePaths>(MockImagePaths());
    Get.put<ResponsiveUtils>(MockResponsiveUtils());
    Get.put<Uuid>(MockUuid());
    Get.put<ToastManager>(MockToastManager());
    twakeAppManager = Get.put<TwakeAppManager>(TwakeAppManager());
    Get.put<GetSessionInteractor>(MockGetSessionInteractor());
    Get.put<GetAuthenticatedAccountInteractor>(MockGetAuthenticatedAccountInteractor());
    Get.put<UpdateAccountCacheInteractor>(MockUpdateAccountCacheInteractor());
    userInfoInteractor = MockGetOidcUserInfoInteractor();
    Get.put<GetOidcUserInfoInteractor>(userInfoInteractor);
    controller = _RefreshController();
  });

  tearDown(() {
    appProviderContainer.read(workplaceFqdnUserInfoProvider.notifier).setFqdn(null);
    appProviderContainer.read(workplaceFqdnEcosystemProvider.notifier).setFqdn(null);
    appProviderContainer.read(driveAttachmentEnabledProvider.notifier).setEnabled(null);
    Get.reset();
  });

  void answerUserInfo(Either<dynamic, dynamic> answer) {
    when(userInfoInteractor.execute(any)).thenAnswer(
      (_) => Stream.value(answer.fold(
        (failure) => Left(failure),
        (success) => Right(success),
      )),
    );
  }

  Future<void> refresh() async {
    controller.setDataToInterceptors(
      baseUrl: 'https://jmap.example.com',
      tokenOIDC: OIDCFixtures.tokenOidcNotExpiredYet,
      oidcConfiguration: OIDCFixtures.oidcConfiguration,
    );
    await pumpEventQueue();
  }

  void loadEcosystem({bool? driveEnabled, String? fqdn}) {
    DriveAttachmentEcosystemHandler().onEcosystemLoaded(LinagoraEcosystem({
      if (driveEnabled != null)
        LinagoraEcosystemIdentifier.driveAttachment:
            DriveAttachmentLinagoraEcosystem(enabled: driveEnabled),
    }));
    appProviderContainer.read(workplaceFqdnEcosystemProvider.notifier).setFqdn(fqdn);
  }

  String? fqdn() => appProviderContainer.read(workplaceFqdnProvider);
  bool driveEnabled() => appProviderContainer.read(driveAttachmentEnabledProvider);

  test('a refresh that reads /userInfo uses its Workplace FQDN', () async {
    answerUserInfo(Right(GetOidcUserInfoSuccess(
      const OidcUserInfo(sub: 'alice', workplaceFqdn: 'alice.workplace.example.com'),
    )));

    await refresh();

    expect(twakeAppManager.oidcUserInfo?.sub, 'alice');
    expect(fqdn(), 'alice.workplace.example.com');
  });

  test('the /userInfo FQDN wins over the ecosystem fallback', () async {
    loadEcosystem(fqdn: 'fallback.example.com');
    answerUserInfo(Right(GetOidcUserInfoSuccess(
      const OidcUserInfo(sub: 'alice', workplaceFqdn: 'alice.workplace.example.com'),
    )));

    await refresh();

    expect(fqdn(), 'alice.workplace.example.com');
  });

  test('a /userInfo with no FQDN falls back to the ecosystem one', () async {
    loadEcosystem(fqdn: 'fallback.example.com');
    answerUserInfo(Right(GetOidcUserInfoSuccess(const OidcUserInfo(sub: 'alice'))));

    await refresh();

    expect(fqdn(), 'fallback.example.com');
  });

  test('a later refresh whose /userInfo fails forgets the user info and its FQDN',
      () async {
    loadEcosystem(fqdn: 'fallback.example.com');
    answerUserInfo(Right(GetOidcUserInfoSuccess(
      const OidcUserInfo(sub: 'alice', workplaceFqdn: 'alice.workplace.example.com'),
    )));
    await refresh();

    answerUserInfo(Left(GetOidcUserInfoFailure(Exception('userinfo down'))));
    await refresh();

    expect(twakeAppManager.oidcUserInfo, isNull);
    expect(fqdn(), 'fallback.example.com');
  });

  test('a /userInfo failure keeps Drive on when the ecosystem enabled it', () async {
    loadEcosystem(driveEnabled: true);
    answerUserInfo(Left(GetOidcUserInfoFailure(Exception('userinfo down'))));

    await refresh();

    expect(driveEnabled(), isTrue);
  });

  test('a /userInfo failure keeps Drive off when the ecosystem disabled it', () async {
    loadEcosystem(driveEnabled: false);
    answerUserInfo(Left(GetOidcUserInfoFailure(Exception('userinfo down'))));

    await refresh();

    expect(driveEnabled(), isFalse);
  });

  test('a /userInfo answer that lands before the ecosystem leaves Drive to it',
      () async {
    answerUserInfo(Left(GetOidcUserInfoFailure(Exception('userinfo down'))));
    await refresh();

    loadEcosystem(driveEnabled: false);

    expect(driveEnabled(), isFalse);
  });
}
