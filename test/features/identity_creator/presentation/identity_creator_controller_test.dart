import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/data/network/dio_client.dart';
import 'package:core/data/network/download/download_client.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/file_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:cross_file/cross_file.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide State;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:html_editor_enhanced/html_editor.dart'
    show HtmlEditorController;
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/upload_attachment_interactor.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_web_controller.dart';
import 'package:tmail_ui_user/features/email/data/datasource_impl/html_datasource_impl.dart';
import 'package:tmail_ui_user/features/email/data/local/html_analyzer.dart';
import 'package:tmail_ui_user/features/identity_creator/data/model/identity_cache_model.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/model/identity_cache.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/usecase/remove_identity_cache_on_web_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/usecase/save_identity_cache_on_web_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/identity_creator_controller.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/model/identity_creator_arguments.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/state/verify_name_view_state.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/usecases/verify_name_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/edit_identity_request.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/utils/identity_utils.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/identity_action_type.dart';
import 'package:tmail_ui_user/features/public_asset/domain/model/public_assets_in_identity_arguments.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/create_public_asset_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/delete_public_assets_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/presentation/public_asset_controller.dart';
import 'package:tmail_ui_user/features/upload/data/network/file_uploader.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/universal_import/html_stub.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import 'identity_creator_controller_test.mocks.dart';

/// A picked file that cannot report its size.
base class _NoSizePlatformFile extends PlatformFile {
  @override
  String get name => 'a.png';

  @override
  Uri get uri => Uri.parse(name);

  @override
  int? lengthSync() => null;

  @override
  Future<int?> length() async => null;

  @override
  Future<Uint8List> readAsBytes() =>
      throw UnsupportedError('not used by this test');

  @override
  Stream<Uint8List> readAsByteStream() =>
      throw UnsupportedError('not used by this test');

  @override
  get xFile => throw UnsupportedError('not used by this test');
}

class _SingleFilePickerPlatform extends FilePickerPlatform {
  _SingleFilePickerPlatform(this._result);

  final PlatformFile? _result;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _result;
}

@GenerateNiceMocks([
  // Base controller mockspecs
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<ToastManager>(),
  MockSpec<TwakeAppManager>(),
  // Identity creator controller mockspecs
  MockSpec<VerifyNameInteractor>(),
  MockSpec<GetAllIdentitiesInteractor>(),
  MockSpec<IdentityUtils>(),
  MockSpec<DioClient>(),
  MockSpec<FileUtils>(),
  MockSpec<FileUploader>(),
  MockSpec<RemoteExceptionThrower>(),
  MockSpec<DownloadClient>(),
  MockSpec<HtmlAnalyzer>(),
  MockSpec<HttpClient>(),
  MockSpec<BuildContext>(),
  MockSpec<BuildOwner>(),
  MockSpec<FocusManager>(),
  MockSpec<DeletePublicAssetsInteractor>(),
  MockSpec<UploadAttachmentInteractor>(),
  MockSpec<CreatePublicAssetInteractor>(),
  MockSpec<HtmlDataSourceImpl>(),
  MockSpec<SaveIdentityCacheOnWebInteractor>(),
  MockSpec<RemoveIdentityCacheOnWebInteractor>(),
  MockSpec<BeforeReconnectManager>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late IdentityCreatorController identityCreatorController;
  late MockVerifyNameInteractor mockVerifyNameInteractor;
  late MockGetAllIdentitiesInteractor mockGetAllIdentitiesInteractor;
  late MockIdentityUtils mockIdentityUtils;
  late MockDeletePublicAssetsInteractor deletePublicAssetsInteractor;
  late MockSaveIdentityCacheOnWebInteractor
  mockSaveIdentityCacheOnWebInteractor;

  late MockCachingManager mockCachingManager;
  late MockLanguageCacheManager mockLanguageCacheManager;
  late MockAuthorizationInterceptors mockAuthorizationInterceptors;
  late MockDynamicUrlInterceptors mockDynamicUrlInterceptors;
  late MockDeleteCredentialInteractor mockDeleteCredentialInteractor;
  late MockLogoutOidcInteractor mockLogoutOidcInteractor;
  late MockDeleteAuthorityOidcInteractor mockDeleteAuthorityOidcInteractor;
  late MockAppToast mockAppToast;
  late MockImagePaths mockImagePaths;
  late MockResponsiveUtils mockResponsiveUtils;
  late MockUuid mockUuid;
  late MockToastManager mockToastManager;
  late MockTwakeAppManager mockTwakeAppManager;

  setUpAll(() {
    //mock base controller
    mockCachingManager = MockCachingManager();
    mockLanguageCacheManager = MockLanguageCacheManager();
    mockAuthorizationInterceptors = MockAuthorizationInterceptors();
    mockDynamicUrlInterceptors = MockDynamicUrlInterceptors();
    mockDeleteCredentialInteractor = MockDeleteCredentialInteractor();
    mockLogoutOidcInteractor = MockLogoutOidcInteractor();
    mockDeleteAuthorityOidcInteractor = MockDeleteAuthorityOidcInteractor();
    mockAppToast = MockAppToast();
    mockImagePaths = MockImagePaths();
    mockResponsiveUtils = MockResponsiveUtils();
    mockUuid = MockUuid();
    mockToastManager = MockToastManager();
    mockTwakeAppManager = MockTwakeAppManager();

    Get.put<CachingManager>(mockCachingManager);
    Get.put<LanguageCacheManager>(mockLanguageCacheManager);
    Get.put<AuthorizationInterceptors>(mockAuthorizationInterceptors);
    Get.put<AuthorizationInterceptors>(
      mockAuthorizationInterceptors,
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(mockDynamicUrlInterceptors);
    Get.put<DeleteCredentialInteractor>(mockDeleteCredentialInteractor);
    Get.put<LogoutOidcInteractor>(mockLogoutOidcInteractor);
    Get.put<DeleteAuthorityOidcInteractor>(mockDeleteAuthorityOidcInteractor);
    Get.put<AppToast>(mockAppToast);
    Get.put<ImagePaths>(mockImagePaths);
    Get.put<ResponsiveUtils>(mockResponsiveUtils);
    Get.put<Uuid>(mockUuid);
    Get.put<ToastManager>(mockToastManager);
    Get.put<TwakeAppManager>(mockTwakeAppManager);

    //mock identity creator controller
    mockVerifyNameInteractor = MockVerifyNameInteractor();
    mockGetAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
    mockIdentityUtils = MockIdentityUtils();
    deletePublicAssetsInteractor = MockDeletePublicAssetsInteractor();
    mockSaveIdentityCacheOnWebInteractor =
        MockSaveIdentityCacheOnWebInteractor();

    Get.put<DioClient>(MockDioClient(), tag: BindingTag.isolateTag);
    Get.put<FileUtils>(MockFileUtils());
    Get.put<FileUploader>(MockFileUploader());
    Get.put<RemoteExceptionThrower>(MockRemoteExceptionThrower());
    Get.put<DownloadClient>(MockDownloadClient());
    Get.put<HtmlAnalyzer>(MockHtmlAnalyzer());
    Get.put<HttpClient>(MockHttpClient());
    Get.put<DeletePublicAssetsInteractor>(
      deletePublicAssetsInteractor,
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

    identityCreatorController = IdentityCreatorController(
      mockVerifyNameInteractor,
      mockGetAllIdentitiesInteractor,
      mockSaveIdentityCacheOnWebInteractor,
      mockIdentityUtils,
    );
  });

  tearDown(() {
    Get.delete<PublicAssetController>(tag: BindingTag.publicAssetBindingsTag);
  });

  group("IdentityCreatorController test:", () {
    final accountId = AccountId(Id('value'));
    final account = Account(AccountName('value'), true, true, {
      CapabilityIdentifier.jmapPublicAsset: DefaultCapability({}),
    });
    final session = Session(
      {},
      {accountId: account},
      {},
      UserName('value'),
      Uri(),
      Uri(),
      Uri(),
      Uri(),
      State('value'),
    );
    String ownEmailAddress = 'user@example.com';

    // A draft is only saved once the identities answer has filled the form.
    void stubIdentitiesLoaded() {
      when(
        mockGetAllIdentitiesInteractor.execute(
          any,
          any,
          properties: anyNamed('properties'),
        ),
      ).thenAnswer(
        (_) => Stream.value(Right(GetAllIdentitiesSuccess(const [], null))),
      );
    }

    test('should call deletePublicAssetsInteractor.execute() '
        'when closeView() is called '
        'and user has picked at lease one image', () {
      // arrange
      final accountId = AccountId(Id('value'));
      final account = Account(AccountName('value'), true, true, {
        CapabilityIdentifier.jmapPublicAsset: DefaultCapability({}),
      });
      final session = Session(
        {},
        {accountId: account},
        {},
        UserName('value'),
        Uri(),
        Uri(),
        Uri(),
        Uri(),
        State('value'),
      );
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );

      // act
      identityCreatorController.onReady();
      expect(identityCreatorController.publicAssetController, isNotNull);
      identityCreatorController.publicAssetController?.newlyPickedPublicAssetIds
          .add(Id('value'));

      final context = MockBuildContext();
      final buildOwner = MockBuildOwner();
      final focusManager = MockFocusManager();
      when(context.owner).thenReturn(buildOwner);
      when(buildOwner.focusManager).thenReturn(focusManager);
      when(focusManager.rootScope).thenReturn(FocusScopeNode());
      identityCreatorController.closeView(context);

      // assert
      verify(
        deletePublicAssetsInteractor.execute(
          session,
          accountId,
          publicAssetIds: anyNamed('publicAssetIds'),
        ),
      ).called(1);
    });

    test('should not call deletePublicAssetsInteractor.execute() '
        'when closeView() is called '
        'and user has not picked any image', () {
      // arrange
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );

      // act
      identityCreatorController.onReady();
      expect(identityCreatorController.publicAssetController, isNotNull);

      final context = MockBuildContext();
      final buildOwner = MockBuildOwner();
      final focusManager = MockFocusManager();
      when(context.owner).thenReturn(buildOwner);
      when(buildOwner.focusManager).thenReturn(focusManager);
      when(focusManager.rootScope).thenReturn(FocusScopeNode());
      identityCreatorController.closeView(context);

      // assert
      verifyNever(
        deletePublicAssetsInteractor.execute(
          session,
          accountId,
          publicAssetIds: anyNamed('publicAssetIds'),
        ),
      );
    });

    test('should call saveIdentityCacheOnWebInteractor.execute() '
        'when the page is hidden on reload', () async {
      // arrange
      PlatformInfo.isTestingForWeb = true;
      const htmlContent = '<p>test</p>';
      const identityName = 'test';
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );
      when(mockVerifyNameInteractor.execute(any, any))
          .thenAnswer((_) => Right(VerifyNameViewState()));
      stubIdentitiesLoaded();

      // act
      identityCreatorController.onReady();
      await pumpEventQueue();
      expect(identityCreatorController.publicAssetController, isNotNull);

      final context = MockBuildContext();
      identityCreatorController.updateNameIdentity(context, identityName);
      identityCreatorController.updateContentHtmlEditor(htmlContent);

      identityCreatorController.onPageHideBrowserListener(Event('pagehide'));
      await untilCalled(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      );

      // assert
      verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          accountId,
          session.username,
          identityCache: IdentityCache(
            identity: Identity(
              name: identityName,
              email: ownEmailAddress,
              bcc: {},
              replyTo: {},
              htmlSignature: Signature(htmlContent),
            ),
            identityActionType: IdentityActionType.create,
            isDefault: null,
            publicAssetsInIdentityArguments: PublicAssetsInIdentityArguments(
              htmlSignature: htmlContent,
              preExistingPublicAssetIds: [],
              newlyPickedPublicAssetIds: [],
            ),
          ),
        ),
      ).called(1);

      PlatformInfo.isTestingForWeb = false;
    });

    test('should call saveIdentityCacheOnWebInteractor.execute() '
        'when session expires', () async {
      // arrange
      PlatformInfo.isTestingForWeb = true;
      const htmlContent = '<p>test</p>';
      const identityName = 'test';
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );
      when(mockVerifyNameInteractor.execute(any, any))
          .thenAnswer((_) => Right(VerifyNameViewState()));
      stubIdentitiesLoaded();

      // act
      identityCreatorController.onReady();
      await pumpEventQueue();
      expect(identityCreatorController.publicAssetController, isNotNull);

      final context = MockBuildContext();
      identityCreatorController.updateNameIdentity(context, identityName);
      identityCreatorController.updateContentHtmlEditor(htmlContent);

      identityCreatorController.onBeforeReconnect();
      await untilCalled(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      );

      // assert
      verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          accountId,
          session.username,
          identityCache: IdentityCache(
            identity: Identity(
              name: identityName,
              email: ownEmailAddress,
              bcc: {},
              replyTo: {},
              htmlSignature: Signature(htmlContent),
            ),
            identityActionType: IdentityActionType.create,
            isDefault: null,
            publicAssetsInIdentityArguments: PublicAssetsInIdentityArguments(
              htmlSignature: htmlContent,
              preExistingPublicAssetIds: [],
              newlyPickedPublicAssetIds: [],
            ),
          ),
        ),
      ).called(1);

      PlatformInfo.isTestingForWeb = false;
    });

    group('when the browser reloads the page', () {
      const pickedEmail = 'bob-guests@example.com';

      Future<IdentityCreatorController> readyControllerWithPickedEmail() async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        final controller = IdentityCreatorController(
          mockVerifyNameInteractor,
          mockGetAllIdentitiesInteractor,
          mockSaveIdentityCacheOnWebInteractor,
          mockIdentityUtils,
        );
        addTearDown(controller.onClose);
        controller.arguments = IdentityCreatorArguments(
          accountId,
          session,
          ownEmailAddress,
        );
        stubIdentitiesLoaded();
        controller.onReady();
        await pumpEventQueue();
        controller.emailOfIdentity.value = EmailAddress(null, pickedEmail);
        clearInteractions(mockSaveIdentityCacheOnWebInteractor);
        return controller;
      }

      List<IdentityCache> capturedCaches() => verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: captureAnyNamed('identityCache'),
        ),
      ).captured.cast<IdentityCache>();

      test('should save the picked email '
          'when the page is hidden', () async {
        final controller = await readyControllerWithPickedEmail();

        await controller.onPageHideBrowserListener(Event('pagehide'));

        expect(capturedCaches().single.identity?.email, pickedEmail);
      });

      test('should not save the draft '
          'when only beforeunload fires, so a cancelled "Leave site?" keeps no stale draft', () async {
        final controller = await readyControllerWithPickedEmail();

        await controller.onBeforeUnloadBrowserListener(Event('beforeunload'));
        await pumpEventQueue();

        verifyNever(
          mockSaveIdentityCacheOnWebInteractor.execute(
            any,
            any,
            identityCache: anyNamed('identityCache'),
          ),
        );
      });
    });

    test('should save replyTo with identity display name '
        'when screen is reloaded and replyTo is selected', () async {
      // arrange
      PlatformInfo.isTestingForWeb = true;
      const htmlContent = '<p>test</p>';
      const identityName = 'Alice Smith';
      const replyToEmail = 'alice@example.com';
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );
      when(mockVerifyNameInteractor.execute(any, any))
          .thenAnswer((_) => Right(VerifyNameViewState()));
      stubIdentitiesLoaded();

      // act
      identityCreatorController.onReady();
      await pumpEventQueue();
      final context = MockBuildContext();
      identityCreatorController.updateNameIdentity(context, identityName);
      identityCreatorController.updateContentHtmlEditor(htmlContent);
      identityCreatorController.replyToOfIdentity.value = EmailAddress(
        null,
        replyToEmail,
      );

      identityCreatorController.onPageHideBrowserListener(Event('pagehide'));
      await untilCalled(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      );

      // assert
      verify(
        mockSaveIdentityCacheOnWebInteractor.execute(
          accountId,
          session.username,
          identityCache: IdentityCache(
            identity: Identity(
              name: identityName,
              email: ownEmailAddress,
              bcc: {},
              replyTo: {EmailAddress(identityName, replyToEmail)},
              htmlSignature: Signature(htmlContent),
            ),
            identityActionType: IdentityActionType.create,
            isDefault: null,
            publicAssetsInIdentityArguments: PublicAssetsInIdentityArguments(
              htmlSignature: htmlContent,
              preExistingPublicAssetIds: [],
              newlyPickedPublicAssetIds: [],
            ),
          ),
        ),
      ).called(1);

      PlatformInfo.isTestingForWeb = false;
    });

    test('should pre-select replyTo by email '
        'when stored replyTo has a display name that differs from the dropdown item name', () async {
      // arrange
      const replyToEmail = 'bob@example.com';
      const displayName = 'Bob Smith';
      final identityId = IdentityId(Id('identity-1'));
      final identityWithNamedReplyTo = Identity(
        id: identityId,
        name: 'Test Identity',
        email: replyToEmail,
        replyTo: {EmailAddress(displayName, replyToEmail)},
        mayDelete: true,
      );

      identityCreatorController.listEmailAddressDefault.clear();
      identityCreatorController.listEmailAddressOfReplyTo.clear();
      identityCreatorController.replyToOfIdentity.value = null;

      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
        identity: identityWithNamedReplyTo,
        actionType: IdentityActionType.edit,
      );

      when(
        mockGetAllIdentitiesInteractor.execute(
          any,
          any,
          properties: anyNamed('properties'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          Right(
            GetAllIdentitiesSuccess([
              Identity(
                id: identityId,
                name: 'Test Identity',
                email: replyToEmail,
                mayDelete: true,
              ),
            ], null),
          ),
        ),
      );

      // act
      identityCreatorController.onReady();
      await pumpEventQueue();

      // assert - replyTo is pre-selected by email, ignoring display name mismatch
      expect(
        identityCreatorController.replyToOfIdentity.value?.email,
        equals(replyToEmail),
      );
    });

    test(
      'should pre-select the owner email address '
      'when creating a new identity and the owner address is not the first one',
      () async {
        // arrange
        identityCreatorController.listEmailAddressDefault.clear();
        identityCreatorController.listEmailAddressOfReplyTo.clear();
        identityCreatorController.emailOfIdentity.value = null;

        identityCreatorController.arguments = IdentityCreatorArguments(
          accountId,
          session,
          ownEmailAddress,
        );

        when(
          mockGetAllIdentitiesInteractor.execute(
            any,
            any,
            properties: anyNamed('properties'),
          ),
        ).thenAnswer(
          (_) => Stream.value(
            Right(
              GetAllIdentitiesSuccess([
                Identity(
                  id: IdentityId(Id('alias')),
                  email: 'alias@example.com',
                ),
                Identity(id: IdentityId(Id('owner')), email: ownEmailAddress),
              ], null),
            ),
          ),
        );

        // act
        identityCreatorController.onReady();
        await pumpEventQueue();

        // assert
        expect(
          identityCreatorController.emailOfIdentity.value?.email,
          equals(ownEmailAddress),
        );
      },
    );

    test(
      'should pre-select the first email address '
      'when creating a new identity and the owner address is empty',
      () async {
        // arrange
        identityCreatorController.listEmailAddressDefault.clear();
        identityCreatorController.listEmailAddressOfReplyTo.clear();
        identityCreatorController.emailOfIdentity.value = null;

        identityCreatorController.arguments = IdentityCreatorArguments(
          accountId,
          session,
          '',
        );

        when(
          mockGetAllIdentitiesInteractor.execute(
            any,
            any,
            properties: anyNamed('properties'),
          ),
        ).thenAnswer(
          (_) => Stream.value(
            Right(
              GetAllIdentitiesSuccess([
                Identity(
                  id: IdentityId(Id('alias')),
                  email: 'alias@example.com',
                ),
                Identity(
                  id: IdentityId(Id('other')),
                  email: 'other@example.com',
                ),
              ], null),
            ),
          ),
        );

        // act
        identityCreatorController.onReady();
        await pumpEventQueue();

        // assert
        expect(
          identityCreatorController.emailOfIdentity.value?.email,
          equals('alias@example.com'),
        );
      },
    );

    test('should pre-select the owner email address '
        'when creating a new identity and the owner address is not in the identities list', () async {
      // arrange
      identityCreatorController.listEmailAddressDefault.clear();
      identityCreatorController.listEmailAddressOfReplyTo.clear();
      identityCreatorController.emailOfIdentity.value = null;

      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );

      when(
        mockGetAllIdentitiesInteractor.execute(
          any,
          any,
          properties: anyNamed('properties'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          Right(
            GetAllIdentitiesSuccess([
              Identity(id: IdentityId(Id('alias')), email: 'alias@example.com'),
              Identity(id: IdentityId(Id('other')), email: 'other@example.com'),
            ], null),
          ),
        ),
      );

      // act
      identityCreatorController.onReady();
      await pumpEventQueue();

      // assert
      expect(
        identityCreatorController.emailOfIdentity.value?.email,
        equals(ownEmailAddress),
      );
    });

    test(
      'should keep the identity email address '
      'when editing an identity whose address is not the owner one',
      () async {
        // arrange
        const aliasEmail = 'alias@example.com';
        final aliasIdentityId = IdentityId(Id('alias'));

        identityCreatorController.listEmailAddressDefault.clear();
        identityCreatorController.listEmailAddressOfReplyTo.clear();
        identityCreatorController.emailOfIdentity.value = null;

        identityCreatorController.arguments = IdentityCreatorArguments(
          accountId,
          session,
          ownEmailAddress,
          identity: Identity(id: aliasIdentityId, email: aliasEmail),
          actionType: IdentityActionType.edit,
        );

        when(
          mockGetAllIdentitiesInteractor.execute(
            any,
            any,
            properties: anyNamed('properties'),
          ),
        ).thenAnswer(
          (_) => Stream.value(
            Right(
              GetAllIdentitiesSuccess([
                Identity(id: IdentityId(Id('owner')), email: ownEmailAddress),
                Identity(id: aliasIdentityId, email: aliasEmail),
              ], null),
            ),
          ),
        );

        // act
        identityCreatorController.onReady();
        await pumpEventQueue();

        // assert
        expect(
          identityCreatorController.emailOfIdentity.value?.email,
          equals(aliasEmail),
        );
      },
    );

    testWidgets('should show cannotSelectThisImage toast '
        'when pickImage() gets a file whose size is unavailable', (
      tester,
    ) async {
      FilePickerPlatform.instance = _SingleFilePickerPlatform(
        _NoSizePlatformFile(),
      );
      clearInteractions(mockAppToast);
      late BuildContext capturedContext;
      await tester.pumpWidget(
        GetMaterialApp(
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: LocalizationService.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      identityCreatorController.pickImage(capturedContext);
      await tester.pumpAndSettle();

      verify(mockAppToast.showToastErrorMessage(any, any)).called(1);
    });

    testWidgets('should show canNotUploadFileToSignature toast '
        'when a non-image file is dropped on the signature', (tester) async {
      String? message;
      when(mockAppToast.showToastErrorMessage(any, any)).thenAnswer(
        (invocation) => message = invocation.positionalArguments[1] as String,
      );
      final dropDir = io.Directory.systemTemp.createTempSync('identity-drop');
      addTearDown(() => dropDir.deleteSync(recursive: true));
      final note = io.File('${dropDir.path}/note.txt')
        ..writeAsStringSync('hello drop');

      await tester.runAsync(() async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          GetMaterialApp(
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: LocalizationService.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  capturedContext = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        await tester.pump();

        identityCreatorController.onLocalFileDropZoneListener(
          context: capturedContext,
          details: DropDoneDetails(
            files: [XFile(note.path, mimeType: 'text/plain')],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
          maxWidth: 600,
        );

        for (var i = 0; i < 100 && message == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });

      expect(message, 'Can not upload this file to signature');
    });

    test('should sanitize a stored signature '
        'before the editor renders it', () async {
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
        identity: Identity(
          id: IdentityId(Id('identity-1')),
          name: 'Test Identity',
          email: ownEmailAddress,
          htmlSignature: Signature(
            '<p>Sig</p><img src="https://x/a.png" onerror="alert(1)">',
          ),
          mayDelete: true,
        ),
        actionType: IdentityActionType.edit,
      );
      when(
        mockGetAllIdentitiesInteractor.execute(
          any,
          any,
          properties: anyNamed('properties'),
        ),
      ).thenAnswer((_) => const Stream.empty());

      identityCreatorController.onReady();
      await pumpEventQueue();

      expect(identityCreatorController.contentHtmlEditor, contains('Sig'));
      expect(
        identityCreatorController.contentHtmlEditor,
        isNot(contains('onerror')),
      );
    });

    test(
      'should expose a sanitized stored signature as the editor initial text '
      'before onReady runs',
      () async {
        // The web editor reads contentHtmlEditor as its initialText during the
        // first build, which happens before onReady sanitizes the stored copy.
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
          identity: Identity(
            id: IdentityId(Id('identity-1')),
            name: 'Test Identity',
            email: ownEmailAddress,
            htmlSignature: Signature(
              '<p>Sig</p><img src="https://x/a.png" onerror="alert(1)">',
            ),
            mayDelete: true,
          ),
          actionType: IdentityActionType.edit,
        );

        expect(controller.contentHtmlEditor, contains('Sig'));
        expect(controller.contentHtmlEditor, isNot(contains('onerror')));
      },
    );

    test('should set the sanitized stored signature '
        'in the web editor', () async {
      PlatformInfo.isTestingForWeb = true;
      final webEditorController = _RecordingHtmlEditorController();
      identityCreatorController.richTextWebController =
          _FakeRichTextWebController(webEditorController);
      addTearDown(() {
        PlatformInfo.isTestingForWeb = false;
        identityCreatorController.richTextWebController = null;
      });
      identityCreatorController.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
        identity: Identity(
          id: IdentityId(Id('identity-1')),
          name: 'Test Identity',
          email: ownEmailAddress,
          htmlSignature: Signature(
            '<p>Sig</p><img src="https://x/a.png" onerror="alert(1)">',
          ),
          mayDelete: true,
        ),
        actionType: IdentityActionType.edit,
      );
      when(
        mockGetAllIdentitiesInteractor.execute(
          any,
          any,
          properties: anyNamed('properties'),
        ),
      ).thenAnswer((_) => const Stream.empty());

      identityCreatorController.onReady();
      await pumpEventQueue();

      expect(webEditorController.text, '<p>Sig</p><img src="https://x/a.png">');
    });

    test('should sanitize the signature '
        'before saving it', () async {
      PlatformInfo.isTestingForWeb = true;
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
      final controller = IdentityCreatorController(
        mockVerifyNameInteractor,
        mockGetAllIdentitiesInteractor,
        mockSaveIdentityCacheOnWebInteractor,
        mockIdentityUtils,
      );
      addTearDown(controller.onClose);
      controller.arguments = IdentityCreatorArguments(
        accountId,
        session,
        ownEmailAddress,
      );
      when(mockVerifyNameInteractor.execute(any, any))
          .thenAnswer((_) => Right(VerifyNameViewState()));

      stubIdentitiesLoaded();
      controller.onReady();
      await pumpEventQueue();
      controller.updateNameIdentity(MockBuildContext(), 'test');
      controller.updateContentHtmlEditor(
        '<p>Sig</p><img src="https://x/a.png" onerror="alert(1)">',
      );
      controller.onPageHideBrowserListener(Event('pagehide'));
      await untilCalled(
        mockSaveIdentityCacheOnWebInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      );

      final cache =
          verify(
                mockSaveIdentityCacheOnWebInteractor.execute(
                  any,
                  any,
                  identityCache: captureAnyNamed('identityCache'),
                ),
              ).captured.single
              as IdentityCache;
      final saved = cache.identity?.htmlSignature?.value ?? '';
      expect(saved, contains('Sig'));
      expect(saved, isNot(contains('onerror')));
    });

    group('when editing an identity with a stored signature', () {
      const storedSignature =
          '<p style="float: left">Sig</p><a href="https://x.example" target="_blank">site</a>';

      Future<String> saveAfter(void Function() edit) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        identityCreatorController.arguments = IdentityCreatorArguments(
          accountId,
          session,
          ownEmailAddress,
          identity: Identity(
            id: IdentityId(Id('identity-1')),
            name: 'Test Identity',
            email: ownEmailAddress,
            htmlSignature: Signature(storedSignature),
            mayDelete: true,
          ),
          actionType: IdentityActionType.edit,
        );
        stubIdentitiesLoaded();
        when(mockVerifyNameInteractor.execute(any, any))
            .thenAnswer((_) => Right(VerifyNameViewState()));

        identityCreatorController.onReady();
        await pumpEventQueue();
        edit();
        identityCreatorController.onPageHideBrowserListener(Event('pagehide'));
        await untilCalled(
          mockSaveIdentityCacheOnWebInteractor.execute(
            any,
            any,
            identityCache: anyNamed('identityCache'),
          ),
        );

        final cache =
            verify(
                  mockSaveIdentityCacheOnWebInteractor.execute(
                    any,
                    any,
                    identityCache: captureAnyNamed('identityCache'),
                  ),
                ).captured.single
                as IdentityCache;
        return cache.identity?.htmlSignature?.value ?? '';
      }

      test('should keep the stored signature as is '
          'when only the name changed', () async {
        final saved = await saveAfter(
          () => identityCreatorController.updateNameIdentity(
            MockBuildContext(),
            'Renamed',
          ),
        );

        expect(saved, storedSignature);
      });

      test('should sanitize the signature '
          'when the user changed it', () async {
        final saved = await saveAfter(
          () => identityCreatorController.updateContentHtmlEditor(
            '<p>New</p><img src="https://x/a.png" onerror="alert(1)">',
          ),
        );

        expect(saved, contains('New'));
        expect(saved, isNot(contains('onerror')));
      });
    });

    group('when the draft of an identity is cached', () {
      final identityId = IdentityId(Id('identity-1'));

      IdentityCreatorController newController() {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        final controller = IdentityCreatorController(
          mockVerifyNameInteractor,
          mockGetAllIdentitiesInteractor,
          mockSaveIdentityCacheOnWebInteractor,
          mockIdentityUtils,
        );
        addTearDown(controller.onClose);
        stubIdentitiesLoaded();
        when(mockVerifyNameInteractor.execute(any, any))
            .thenAnswer((_) => Right(VerifyNameViewState()));
        return controller;
      }

      Future<IdentityCache> cacheSavedOnPageHide({
        Identity? identity,
        IdentityActionType actionType = IdentityActionType.create,
      }) async {
        final controller = newController();
        controller.arguments = IdentityCreatorArguments(
          accountId,
          session,
          ownEmailAddress,
          identity: identity,
          actionType: actionType,
        );
        controller.onReady();
        await pumpEventQueue();
        clearInteractions(mockSaveIdentityCacheOnWebInteractor);

        await controller.onPageHideBrowserListener(Event('pagehide'));

        return verify(
              mockSaveIdentityCacheOnWebInteractor.execute(
                any,
                any,
                identityCache: captureAnyNamed('identityCache'),
              ),
            ).captured.single
            as IdentityCache;
      }

      test('should keep the id of the identity '
          'when the draft of an existing identity is saved', () async {
        final cache = await cacheSavedOnPageHide(
          identity: Identity(
            id: identityId,
            name: 'Test Identity',
            email: ownEmailAddress,
          ),
          actionType: IdentityActionType.edit,
        );

        expect(cache.identity?.id, identityId);
      });

      test('should have no id '
          'when the draft of a new identity is saved', () async {
        final cache = await cacheSavedOnPageHide();

        expect(cache.identity?.id, isNull);
      });

      test('should keep the id of the identity '
          'when the cache goes through its stored JSON', () {
        final cache = IdentityCache(
          identity: Identity(id: identityId, name: 'Test Identity'),
          identityActionType: IdentityActionType.edit,
          isDefault: false,
          publicAssetsInIdentityArguments: null,
        );

        final stored = jsonEncode(
          IdentityCacheModel.fromDomain(cache).toJson(),
        );
        final restored = IdentityCacheModel.fromJson(jsonDecode(stored));

        expect(restored.identity?.id, identityId);
      });

      testWidgets(
        'should build an edit request with the id '
        'when saving a draft restored from the cache of an existing identity',
        (tester) async {
          final cache = (await tester.runAsync(
            () => cacheSavedOnPageHide(
              identity: Identity(
                id: identityId,
                name: 'Test Identity',
                email: ownEmailAddress,
              ),
              actionType: IdentityActionType.edit,
            ),
          ))!;
          final restoredCache = IdentityCacheModel.fromJson(
            jsonDecode(
              jsonEncode(IdentityCacheModel.fromDomain(cache).toJson()),
            ),
          );
          final restoredController = newController();
          restoredController.arguments = IdentityCreatorArguments(
            accountId,
            session,
            ownEmailAddress,
            identity: restoredCache.identity,
            isDefault: restoredCache.isDefault,
            publicAssetsInIdentityArguments:
                restoredCache.publicAssetsInIdentityArguments,
            actionType: restoredCache.identityActionType,
          );
          restoredController.onReady();
          late BuildContext capturedContext;
          await tester.pumpWidget(
            GetMaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    capturedContext = context;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          );
          Object? result;
          Get.to<Object?>(() => const SizedBox.shrink())
              ?.then((value) => result = value);
          await tester.pumpAndSettle();

          restoredController.createNewIdentity(capturedContext);
          await tester.runAsync(pumpEventQueue);
          await tester.pumpAndSettle();

          expect(result, isA<EditIdentityRequest>());
          expect((result as EditIdentityRequest).identityId, identityId);
        },
      );

      group('when the identity is opened with a sort order capable server', () {
        final sortOrderSession = Session(
          {},
          {
            accountId: Account(AccountName('value'), true, true, {
              CapabilityIdentifier.jmapPublicAsset: DefaultCapability({}),
              CapabilityIdentifier.jamesSortOrder: DefaultCapability({}),
            }),
          },
          {},
          UserName('value'),
          Uri(),
          Uri(),
          Uri(),
          Uri(),
          State('value'),
        );

        IdentityCreatorController openedController({
          required int sortOrder,
          bool? isDefault,
          Either<Failure, Success>? fetchResult,
          Stream<Either<Failure, Success>>? fetchStream,
        }) {
          final controller = newController();
          final identities = [
            Identity(
              id: identityId,
              name: 'Test Identity',
              email: ownEmailAddress,
              sortOrder: UnsignedInt(sortOrder),
            ),
            Identity(
              id: IdentityId(Id('identity-2')),
              name: 'Other Identity',
              email: ownEmailAddress,
              sortOrder: UnsignedInt(sortOrder == 0 ? 100 : 0),
            ),
          ];
          when(mockIdentityUtils.getSmallestOrderedIdentity(any)).thenAnswer(
            (invocation) => IdentityUtils().getSmallestOrderedIdentity(
              invocation.positionalArguments.first,
            ),
          );
          when(
            mockGetAllIdentitiesInteractor.execute(
              any,
              any,
              properties: anyNamed('properties'),
            ),
          ).thenAnswer(
            (_) =>
                fetchStream ??
                Stream.value(
                  fetchResult ??
                      Right(GetAllIdentitiesSuccess(identities, State('state'))),
                ),
          );
          controller.arguments = IdentityCreatorArguments(
            accountId,
            sortOrderSession,
            ownEmailAddress,
            identity: identities.first,
            isDefault: isDefault,
            actionType: IdentityActionType.edit,
          );
          controller.onReady();
          return controller;
        }

        Future<IdentityCache> cacheOnPageHide(
          IdentityCreatorController controller,
        ) async {
          clearInteractions(mockSaveIdentityCacheOnWebInteractor);
          await controller.onPageHideBrowserListener(Event('pagehide'));
          return verify(
                mockSaveIdentityCacheOnWebInteractor.execute(
                  any,
                  any,
                  identityCache: captureAnyNamed('identityCache'),
                ),
              ).captured.single
              as IdentityCache;
        }

        Right<Failure, Success> listing(int sortOrder) => Right(
          GetAllIdentitiesSuccess([
            Identity(
              id: identityId,
              name: 'Test Identity',
              email: ownEmailAddress,
              sortOrder: UnsignedInt(sortOrder),
            ),
            Identity(
              id: IdentityId(Id('identity-2')),
              name: 'Other Identity',
              email: ownEmailAddress,
              sortOrder: UnsignedInt(sortOrder == 0 ? 100 : 0),
            ),
          ], State('state')),
        );

        test('should not cache the default choice '
            'when the identities fail to load', () async {
          final controller = openedController(
            sortOrder: 0,
            fetchResult: Left(GetAllIdentitiesFailure(Exception())),
          );
          await pumpEventQueue();

          final cache = await cacheOnPageHide(controller);

          expect(cache.isDefault, isNull);
        });

        test('should be default when restored from a draft '
            'cached after the identities failed to load and the server lists '
            'it as default', () async {
          final controller = openedController(
            sortOrder: 0,
            fetchResult: Left(GetAllIdentitiesFailure(Exception())),
          );
          await pumpEventQueue();
          final cache = await cacheOnPageHide(controller);

          final restored = openedController(
            sortOrder: 0,
            isDefault: cache.isDefault,
          );
          await pumpEventQueue();

          expect(restored.isDefaultIdentity.value, isTrue);
        });

        for (final (sortOrder, expected) in [(0, true), (100, false)]) {
          test('should cache the loaded default choice ($expected) '
              'when the page is hidden after the identities load', () async {
            final controller = openedController(sortOrder: sortOrder);
            await pumpEventQueue();

            final cache = await cacheOnPageHide(controller);

            expect(cache.isDefault, expected);
          });
        }

        test('should keep the default the user ticked '
            'when the identities load after a restored unchecked draft '
            'and the server does not list it as default', () async {
          final fetch = StreamController<Either<Failure, Success>>();
          addTearDown(fetch.close);
          final controller = openedController(
            sortOrder: 100,
            isDefault: false,
            fetchStream: fetch.stream,
          );
          await pumpEventQueue();

          controller.onCheckboxChanged();
          fetch.add(listing(100));
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isTrue);
        });

        test('should keep the default unticked by the user '
            'when the identities load after a restored checked draft '
            'and the server lists it as default', () async {
          final fetch = StreamController<Either<Failure, Success>>();
          addTearDown(fetch.close);
          final controller = openedController(
            sortOrder: 0,
            isDefault: true,
            fetchStream: fetch.stream,
          );
          await pumpEventQueue();

          controller.onCheckboxChanged();
          fetch.add(listing(0));
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isFalse);
        });

        test('should keep the default the user ticked '
            'when the identities load and there is no restored choice '
            'and the server does not list it as default', () async {
          final fetch = StreamController<Either<Failure, Success>>();
          addTearDown(fetch.close);
          final controller = openedController(
            sortOrder: 100,
            fetchStream: fetch.stream,
          );
          await pumpEventQueue();

          controller.onCheckboxChanged();
          fetch.add(listing(100));
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isTrue);
        });

        test('should not be default '
            'when the restored draft had the default unchecked '
            'and the server lists the identity as default', () async {
          final controller = openedController(sortOrder: 0, isDefault: false);
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isFalse);
        });

        test('should be default '
            'when the restored draft had the default checked', () async {
          final controller = openedController(sortOrder: 100, isDefault: true);
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isTrue);
        });

        test('should follow the server and be default '
            'when there is no restored selection and the server lists it as default', () async {
          final controller = openedController(sortOrder: 0);
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isTrue);
        });

        test('should follow the server and not be default '
            'when there is no restored selection and the server does not list it as default', () async {
          final controller = openedController(sortOrder: 100);
          await pumpEventQueue();

          expect(controller.isDefaultIdentity.value, isFalse);
        });

        for (final scenario in <(String, Either<Failure, Success>)>[
          (
            'the identities fail to load',
            Left(GetAllIdentitiesFailure(Exception())),
          ),
          (
            'the identities list is empty',
            Right(GetAllIdentitiesSuccess([], State('state'))),
          ),
        ]) {
          test(
            'should be default '
            'when the restored draft had the default checked and ${scenario.$1}',
            () async {
              final controller = openedController(
                sortOrder: 100,
                isDefault: true,
                fetchResult: scenario.$2,
              );
              await pumpEventQueue();

              expect(controller.isDefaultIdentity.value, isTrue);
            },
          );

          test(
            'should not be default '
            'when the restored draft had the default unchecked and ${scenario.$1}',
            () async {
              final controller = openedController(
                sortOrder: 0,
                isDefault: false,
                fetchResult: scenario.$2,
              );
              await pumpEventQueue();

              expect(controller.isDefaultIdentity.value, isFalse);
            },
          );

          test(
            'should not be default '
            'when there is no restored selection and ${scenario.$1}',
            () async {
              final controller = openedController(
                sortOrder: 0,
                fetchResult: scenario.$2,
              );
              await pumpEventQueue();

              expect(controller.isDefaultIdentity.value, isFalse);
            },
          );
        }

        testWidgets('should build an edit request that is not default '
            'when saving a restored draft with the default unchecked', (
          tester,
        ) async {
          final controller = openedController(sortOrder: 0, isDefault: false);
          late BuildContext capturedContext;
          await tester.pumpWidget(
            GetMaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    capturedContext = context;
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          );
          Object? result;
          Get.to<Object?>(() => const SizedBox.shrink())
              ?.then((value) => result = value);
          await tester.pumpAndSettle();
          await tester.runAsync(pumpEventQueue);

          controller.createNewIdentity(capturedContext);
          await tester.runAsync(pumpEventQueue);
          await tester.pumpAndSettle();

          expect(result, isA<EditIdentityRequest>());
          expect((result as EditIdentityRequest).isDefaultIdentity, isFalse);
        });
      });
    });
  });
}

class _RecordingHtmlEditorController extends Fake
    implements HtmlEditorController {
  String? text;

  @override
  void setText(String text) => this.text = text;
}

class _FakeRichTextWebController extends RichTextWebController {
  _FakeRichTextWebController(this._editorController);

  final HtmlEditorController _editorController;

  @override
  HtmlEditorController get editorController => _editorController;
}
