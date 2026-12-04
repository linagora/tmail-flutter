@TestOn('chrome')

import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/data/network/dio_client.dart';
import 'package:core/data/network/download/download_client.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/file_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/upload_attachment_interactor.dart';
import 'package:tmail_ui_user/features/email/data/datasource_impl/html_datasource_impl.dart';
import 'package:tmail_ui_user/features/email/data/local/html_analyzer.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/model/identity_cache.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/usecase/remove_identity_cache_on_web_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/identity_creator_controller.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/model/identity_creator_arguments.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/create_public_asset_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/delete_public_assets_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/presentation/public_asset_controller.dart';
import 'package:tmail_ui_user/features/upload/data/network/file_uploader.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

import 'identity_creator_controller_test.mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pickedEmail = 'bob-guests@example.com';
  const ownEmailAddress = 'user@example.com';

  late MockVerifyNameInteractor mockVerifyNameInteractor;
  late MockGetAllIdentitiesInteractor mockGetAllIdentitiesInteractor;
  late MockIdentityUtils mockIdentityUtils;
  late MockSaveIdentityCacheOnWebInteractor mockSaveIdentityCacheOnWebInteractor;
  late MockRemoveIdentityCacheOnWebInteractor mockRemoveIdentityCacheOnWebInteractor;

  final accountId = AccountId(Id('value'));
  final session = Session(
    {},
    {
      accountId: Account(
        AccountName('value'),
        true,
        true,
        {CapabilityIdentifier.jmapPublicAsset: DefaultCapability({})},
      ),
    },
    {},
    UserName('value'),
    Uri(),
    Uri(),
    Uri(),
    Uri(),
    State('value'),
  );

  setUpAll(() {
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    final authInterceptors = MockAuthorizationInterceptors();
    Get.put<AuthorizationInterceptors>(authInterceptors);
    Get.put<AuthorizationInterceptors>(
      authInterceptors,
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
    Get.put<TwakeAppManager>(MockTwakeAppManager());
    Get.put<DioClient>(MockDioClient(), tag: BindingTag.isolateTag);
    Get.put<FileUtils>(MockFileUtils());
    Get.put<FileUploader>(MockFileUploader());
    Get.put<RemoteExceptionThrower>(MockRemoteExceptionThrower());
    Get.put<DownloadClient>(MockDownloadClient());
    Get.put<HtmlAnalyzer>(MockHtmlAnalyzer());
    Get.put<HttpClient>(MockHttpClient());
    Get.put<DeletePublicAssetsInteractor>(
      MockDeletePublicAssetsInteractor(),
      tag: BindingTag.publicAssetBindingsTag,
    );
    Get.put<UploadAttachmentInteractor>(MockUploadAttachmentInteractor());
    Get.put<CreatePublicAssetInteractor>(MockCreatePublicAssetInteractor());
    Get.put<HtmlDataSourceImpl>(
      MockHtmlDataSourceImpl(),
      tag: BindingTag.publicAssetBindingsTag,
    );
    Get.put<BeforeReconnectManager>(MockBeforeReconnectManager());
    Get.testMode = true;
  });

  setUp(() {
    mockVerifyNameInteractor = MockVerifyNameInteractor();
    mockGetAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
    mockIdentityUtils = MockIdentityUtils();
    mockSaveIdentityCacheOnWebInteractor =
        MockSaveIdentityCacheOnWebInteractor();
    mockRemoveIdentityCacheOnWebInteractor =
        MockRemoveIdentityCacheOnWebInteractor();
    when(mockRemoveIdentityCacheOnWebInteractor.execute())
        .thenAnswer((_) => const Stream.empty());
    Get.put<RemoveIdentityCacheOnWebInteractor>(
      mockRemoveIdentityCacheOnWebInteractor,
      tag: BindingTag.restoreIdentityCacheInteractorBindingsTag,
    );
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    Get.delete<PublicAssetController>(tag: BindingTag.publicAssetBindingsTag);
    Get.delete<RemoveIdentityCacheOnWebInteractor>(
      tag: BindingTag.restoreIdentityCacheInteractorBindingsTag,
    );
  });

  void dispatchTransition(String type, {required bool persisted}) {
    web.window.dispatchEvent(
      web.PageTransitionEvent(
        type,
        web.PageTransitionEventInit(persisted: persisted),
      ),
    );
  }

  Future<IdentityCreatorController> readyControllerWithPickedEmail() async {
    PlatformInfo.isTestingForWeb = true;
    final controller = IdentityCreatorController(
      mockVerifyNameInteractor,
      mockGetAllIdentitiesInteractor,
      mockSaveIdentityCacheOnWebInteractor,
      mockIdentityUtils,
    );
    controller.arguments = IdentityCreatorArguments(
      accountId,
      session,
      ownEmailAddress,
    );
    when(mockGetAllIdentitiesInteractor.execute(
      any,
      any,
      properties: anyNamed('properties'),
    )).thenAnswer(
      // A draft is only saved once the identities answer has filled the form.
      (_) => Stream.value(Right(GetAllIdentitiesSuccess(const [], null))),
    );
    controller.onReady();
    await pumpEventQueue();
    controller.emailOfIdentity.value = EmailAddress(null, pickedEmail);
    clearInteractions(mockSaveIdentityCacheOnWebInteractor);
    return controller;
  }

  group('pagehide on the browser window', () {
    test(
      'should save the draft '
      'when pagehide fires on the window',
    () async {
      final controller = await readyControllerWithPickedEmail();
      addTearDown(controller.onClose);

      web.window.dispatchEvent(
        web.PageTransitionEvent(
          'pagehide',
          web.PageTransitionEventInit(persisted: false),
        ),
      );
      await pumpEventQueue();

      final captured = verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: captureAnyNamed('identityCache'),
        ),
      ).captured.cast<IdentityCache>();
      expect(captured.single.identity?.email, pickedEmail);
    });

    test(
      'should save the draft '
      'when pagehide enters the back/forward cache (persisted)',
    () async {
      final controller = await readyControllerWithPickedEmail();
      addTearDown(controller.onClose);

      dispatchTransition('pagehide', persisted: true);
      await pumpEventQueue();

      final captured = verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: captureAnyNamed('identityCache'),
        ),
      ).captured.cast<IdentityCache>();
      expect(captured.single.identity?.email, pickedEmail);
    });

    test(
      'should remove the saved draft '
      'when pageshow restores the page from the back/forward cache (persisted)',
    () async {
      final controller = await readyControllerWithPickedEmail();
      addTearDown(controller.onClose);

      dispatchTransition('pageshow', persisted: true);
      await pumpEventQueue();

      verify(mockRemoveIdentityCacheOnWebInteractor.execute()).called(1);
    });

    test(
      'should keep the saved draft '
      'when pageshow is not from the back/forward cache',
    () async {
      final controller = await readyControllerWithPickedEmail();
      addTearDown(controller.onClose);

      dispatchTransition('pageshow', persisted: false);
      await pumpEventQueue();

      verifyNever(mockRemoveIdentityCacheOnWebInteractor.execute());
    });

    test(
      'should not save the draft '
      'when pagehide fires after onClose',
    () async {
      final controller = await readyControllerWithPickedEmail();

      controller.onClose();
      dispatchTransition('pagehide', persisted: false);
      await pumpEventQueue();

      verifyNever(mockSaveIdentityCacheOnWebInteractor.execute(
        any,
        any,
        identityCache: anyNamed('identityCache'),
      ));
    });

    test(
      'should not remove the draft '
      'when pageshow fires after onClose',
    () async {
      final controller = await readyControllerWithPickedEmail();

      controller.onClose();
      dispatchTransition('pageshow', persisted: true);
      await pumpEventQueue();

      verifyNever(mockRemoveIdentityCacheOnWebInteractor.execute());
    });
  });
}
