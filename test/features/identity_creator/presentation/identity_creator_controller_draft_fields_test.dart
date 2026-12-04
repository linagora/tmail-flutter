import 'dart:async';
import 'dart:convert';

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
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart' hide State;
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
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/upload_attachment_interactor.dart';
import 'package:tmail_ui_user/features/email/data/datasource_impl/html_datasource_impl.dart';
import 'package:tmail_ui_user/features/email/data/local/html_analyzer.dart';
import 'package:tmail_ui_user/features/identity_creator/data/model/identity_cache_model.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/model/identity_cache.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/identity_creator_controller.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/model/identity_creator_arguments.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/state/verify_name_view_state.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/edit_identity_request.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/utils/identity_utils.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/identity_action_type.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/create_public_asset_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/domain/usecase/delete_public_assets_interactor.dart';
import 'package:tmail_ui_user/features/public_asset/presentation/public_asset_controller.dart';
import 'package:tmail_ui_user/features/upload/data/network/file_uploader.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:tmail_ui_user/main/universal_import/html_stub.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import 'identity_creator_controller_test.mocks.dart';

/// The draft of an edited identity must keep the fields the user did not
/// touch, and keep cleared the ones the user cleared.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ownEmailAddress = 'user@example.com';
  const replyToEmail = 'reply@example.com';
  const bccEmail = 'bcc@example.com';
  const signature = '<p>Sig</p>';

  late MockVerifyNameInteractor mockVerifyNameInteractor;
  late MockGetAllIdentitiesInteractor mockGetAllIdentitiesInteractor;
  late MockIdentityUtils mockIdentityUtils;
  late MockSaveIdentityCacheOnWebInteractor mockSaveIdentityCacheOnWebInteractor;

  final accountId = AccountId(Id('value'));
  final session = Session(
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
  final identityId = IdentityId(Id('identity-1'));
  final editedIdentity = Identity(
    id: identityId,
    name: 'Test Identity',
    email: ownEmailAddress,
    replyTo: {EmailAddress('Reply Name', replyToEmail)},
    bcc: {EmailAddress(null, bccEmail)},
    htmlSignature: Signature(signature),
    sortOrder: UnsignedInt(0),
  );
  final listing = Right<Failure, Success>(
    GetAllIdentitiesSuccess([
      editedIdentity,
      Identity(
        id: IdentityId(Id('identity-2')),
        name: 'Reply Identity',
        email: replyToEmail,
        sortOrder: UnsignedInt(100),
      ),
    ], State('state')),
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
    PlatformInfo.isTestingForWeb = true;
    mockVerifyNameInteractor = MockVerifyNameInteractor();
    mockGetAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
    mockIdentityUtils = MockIdentityUtils();
    mockSaveIdentityCacheOnWebInteractor =
        MockSaveIdentityCacheOnWebInteractor();
    when(mockVerifyNameInteractor.execute(any, any))
        .thenAnswer((_) => Right(VerifyNameViewState()));
    when(mockIdentityUtils.getSmallestOrderedIdentity(any)).thenAnswer(
      (invocation) => IdentityUtils().getSmallestOrderedIdentity(
        invocation.positionalArguments.first,
      ),
    );
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    Get.delete<PublicAssetController>(tag: BindingTag.publicAssetBindingsTag);
  });

  IdentityCreatorController openForEdit({
    required Stream<Either<Failure, Success>> fetch,
    IdentityCache? draft,
    Identity? identity,
  }) {
    final controller = IdentityCreatorController(
      mockVerifyNameInteractor,
      mockGetAllIdentitiesInteractor,
      mockSaveIdentityCacheOnWebInteractor,
      mockIdentityUtils,
    );
    addTearDown(controller.onClose);
    when(
      mockGetAllIdentitiesInteractor.execute(
        any,
        any,
        properties: anyNamed('properties'),
      ),
    ).thenAnswer((_) => fetch);
    controller.arguments = IdentityCreatorArguments(
      accountId,
      session,
      ownEmailAddress,
      identity: draft?.identity ?? identity ?? editedIdentity,
      isDefault: draft?.isDefault,
      publicAssetsInIdentityArguments: draft?.publicAssetsInIdentityArguments,
      actionType: IdentityActionType.edit,
    );
    controller.onReady();
    return controller;
  }

  void verifyNothingSaved() => verifyNever(
    mockSaveIdentityCacheOnWebInteractor.execute(
      any,
      any,
      identityCache: anyNamed('identityCache'),
    ),
  );

  Future<IdentityCache> draftOnPageHide(
    IdentityCreatorController controller,
  ) async {
    clearInteractions(mockSaveIdentityCacheOnWebInteractor);
    await controller.onPageHideBrowserListener(Event('pagehide'));
    final cache = verify(
          mockSaveIdentityCacheOnWebInteractor.execute(
            any,
            any,
            identityCache: captureAnyNamed('identityCache'),
          ),
        ).captured.single
        as IdentityCache;
    // Read back as the reloaded page does.
    return IdentityCacheModel.fromJson(
      jsonDecode(jsonEncode(IdentityCacheModel.fromDomain(cache).toJson())),
    );
  }

  Future<EditIdentityRequest> saveRequest(
    WidgetTester tester,
    IdentityCreatorController controller,
  ) async {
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

    controller.createNewIdentity(capturedContext);
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();

    return result as EditIdentityRequest;
  }

  group('when an identity with a bcc and a reply-to is edited', () {
    test('should save no draft '
        'when the page is hidden before the identities load', () async {
      final fetch = StreamController<Either<Failure, Success>>();
      addTearDown(fetch.close);
      final controller = openForEdit(fetch: fetch.stream);
      await pumpEventQueue();

      await controller.onPageHideBrowserListener(Event('pagehide'));
      await pumpEventQueue();

      verifyNothingSaved();
    });

    test('should save no draft '
        'when a reconnect starts before the identities load', () async {
      final fetch = StreamController<Either<Failure, Success>>();
      addTearDown(fetch.close);
      final controller = openForEdit(fetch: fetch.stream);
      await pumpEventQueue();

      await controller.onBeforeReconnect();
      await pumpEventQueue();

      verifyNothingSaved();
    });

    test('should save the original email, bcc and reply-to '
        'when the page is hidden after the identities load', () async {
      final fetch = StreamController<Either<Failure, Success>>();
      addTearDown(fetch.close);
      final controller = openForEdit(fetch: fetch.stream);
      await pumpEventQueue();
      fetch.add(listing);
      await pumpEventQueue();

      final draft = await draftOnPageHide(controller);

      expect(draft.identity?.email, ownEmailAddress);
      expect(draft.identity?.bcc, {EmailAddress(null, bccEmail)});
      expect(
        draft.identity?.replyTo?.map((address) => address.email),
        [replyToEmail],
      );
    });

    test('should save a draft '
        'when the identities fail to load', () async {
      final controller = openForEdit(
        fetch: Stream.value(Left(GetAllIdentitiesFailure(Exception()))),
      );
      await pumpEventQueue();

      final draft = await draftOnPageHide(controller);

      expect(draft.identity?.email, ownEmailAddress);
      expect(draft.identity?.bcc, {EmailAddress(null, bccEmail)});
    });

    testWidgets('should send the same edit request as without a draft '
        'when an unchanged draft is restored and saved', (tester) async {
      final original = openForEdit(fetch: Stream.value(listing));
      final draft = (await tester.runAsync(() async {
        await pumpEventQueue();
        return draftOnPageHide(original);
      }))!;
      final restored = openForEdit(fetch: Stream.value(listing), draft: draft);
      await tester.runAsync(pumpEventQueue);

      final withoutDraft = await saveRequest(tester, original);
      final withDraft = await saveRequest(tester, restored);

      expect(withDraft, withoutDraft);
      expect(withDraft.identityId, identityId);
      expect(withDraft.isDefaultIdentity, isTrue);
      final request = withDraft.identityRequest;
      expect(request.name, 'Test Identity');
      expect(request.replyTo, {EmailAddress('Test Identity', replyToEmail)});
      expect(request.bcc, {EmailAddress(null, bccEmail)});
      expect(request.htmlSignature?.value, signature);
      expect(request.sortOrder, UnsignedInt(0));
    });

    testWidgets('should keep the bcc and reply-to cleared '
        'when a draft where the user cleared them is restored and saved', (
      tester,
    ) async {
      final original = openForEdit(fetch: Stream.value(listing));
      final draft = (await tester.runAsync(() async {
        await pumpEventQueue();
        original.replyToOfIdentity.value = original.noneEmailAddress;
        original.inputBccIdentityController.clear();
        original.updateBccOfIdentity(null);
        return draftOnPageHide(original);
      }))!;
      final restored = openForEdit(fetch: Stream.value(listing), draft: draft);
      await tester.runAsync(pumpEventQueue);

      final request = (await saveRequest(tester, restored)).identityRequest;

      expect(restored.replyToOfIdentity.value, restored.noneEmailAddress);
      expect(request.replyTo, isEmpty);
      expect(request.bcc, isEmpty);
    });
  });

  group('when an identity with a reply-to outside the account is edited', () {
    const externalReplyToEmail = 'someone@other.org';
    final externalReplyTo = EmailAddress(null, externalReplyToEmail);
    final identityWithExternalReplyTo = Identity(
      id: identityId,
      name: 'Test Identity',
      email: ownEmailAddress,
      replyTo: {EmailAddress('Someone', externalReplyToEmail)},
      htmlSignature: Signature(signature),
      sortOrder: UnsignedInt(0),
    );
    final savedReplyTo = {EmailAddress('Test Identity', externalReplyToEmail)};

    IdentityCreatorController openWithExternalReplyTo(
      Stream<Either<Failure, Success>> fetch,
    ) => openForEdit(fetch: fetch, identity: identityWithExternalReplyTo);

    testWidgets('should select and keep it on save', (tester) async {
      final controller = openWithExternalReplyTo(Stream.value(listing));
      await tester.runAsync(pumpEventQueue);

      final request = (await saveRequest(tester, controller)).identityRequest;

      expect(controller.replyToOfIdentity.value, externalReplyTo);
      expect(controller.listEmailAddressOfReplyTo, contains(externalReplyTo));
      expect(request.replyTo, savedReplyTo);
    });

    testWidgets('should select and keep it on save '
        'when the identities fail to load', (tester) async {
      final controller = openWithExternalReplyTo(
        Stream.value(Left(GetAllIdentitiesFailure(Exception()))),
      );
      await tester.runAsync(pumpEventQueue);

      final request = (await saveRequest(tester, controller)).identityRequest;

      expect(controller.replyToOfIdentity.value, externalReplyTo);
      expect(request.replyTo, savedReplyTo);
    });

    testWidgets('should keep it on save '
        'when an unchanged draft is restored', (tester) async {
      final original = openWithExternalReplyTo(Stream.value(listing));
      final draft = (await tester.runAsync(() async {
        await pumpEventQueue();
        return draftOnPageHide(original);
      }))!;
      final restored = openForEdit(fetch: Stream.value(listing), draft: draft);
      await tester.runAsync(pumpEventQueue);

      final request = (await saveRequest(tester, restored)).identityRequest;

      expect(restored.replyToOfIdentity.value, externalReplyTo);
      expect(request.replyTo, savedReplyTo);
    });

    testWidgets('should send no reply-to '
        'when the user selects None', (tester) async {
      final controller = openWithExternalReplyTo(Stream.value(listing));
      await tester.runAsync(pumpEventQueue);
      controller.replyToOfIdentity.value = controller.noneEmailAddress;

      final request = (await saveRequest(tester, controller)).identityRequest;

      expect(request.replyTo, isEmpty);
    });
  });

  test('should select the account address and add no entry '
      'when the reply-to is one of the account addresses', () async {
    final controller = openForEdit(fetch: Stream.value(listing));
    await pumpEventQueue();

    final matches = controller.listEmailAddressOfReplyTo
        .where((address) => address.email == replyToEmail);
    expect(matches, hasLength(1));
    expect(controller.replyToOfIdentity.value, same(matches.single));
  });
}
