import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:mockito/mockito.dart';
import 'package:model/extensions/identity_extension.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/model/identity_cache.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/state/get_identity_cache_on_web_state.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/usecase/remove_identity_cache_on_web_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/presentation/model/identity_creator_arguments.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/create_new_identity_request.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/edit_identity_request.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/create_new_identity_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/edit_identity_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/identities_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/identity_action_type.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../../../../fixtures/session_fixtures.dart';
import '../../../../identity_creator/presentation/identity_creator_controller_test.mocks.dart'
    show MockRemoveIdentityCacheOnWebInteractor;
import 'identities_controller_test.mocks.dart';

final _getAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
final _createNewIdentityInteractor = MockCreateNewIdentityInteractor();
final _editIdentityInteractor = MockEditIdentityInteractor();
final _saveIdentityCacheInteractor = MockSaveIdentityCacheOnWebInteractor();
final _dashboardController = MockManageAccountDashBoardController();

/// Opens the identity creator without a navigator: records the arguments and
/// returns what the user would have saved.
class _IdentitiesControllerWithFakeCreator extends IdentitiesController {
  _IdentitiesControllerWithFakeCreator()
      : super(
          _getAllIdentitiesInteractor,
          MockDeleteIdentityInteractor(),
          _createNewIdentityInteractor,
          _editIdentityInteractor,
          MockCreateNewDefaultIdentityInteractor(),
          MockEditDefaultIdentityInteractor(),
          MockTransformListSignatureInteractor(),
          _saveIdentityCacheInteractor,
        );

  final openedArguments = <IdentityCreatorArguments>[];
  dynamic creatorResult;

  @override
  Future<dynamic> openIdentityCreator(IdentityCreatorArguments arguments) async {
    openedArguments.add(arguments);
    return creatorResult;
  }
}

class _FakeBuildContext extends Fake implements BuildContext {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final accountId = AccountId(Id('value'));
  final existingIdentity = Identity(
    id: IdentityId(Id('identity-1')),
    name: 'Existing',
    email: 'user@example.com',
    mayDelete: true,
  );
  final createRequest = CreateNewIdentityRequest(
    Id('creation-1'),
    Identity(name: 'New identity'),
  );
  final editRequest = EditIdentityRequest(
    identityId: existingIdentity.id!,
    identityRequest: existingIdentity.toIdentityRequest(),
  );

  late MockRemoveIdentityCacheOnWebInteractor removeIdentityCacheInteractor;
  late _IdentitiesControllerWithFakeCreator controller;

  setUpAll(() {
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    final authorizationInterceptors = MockAuthorizationInterceptors();
    Get.put<AuthorizationInterceptors>(authorizationInterceptors);
    Get.put<AuthorizationInterceptors>(
      authorizationInterceptors,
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
    Get.put<GetSessionInteractor>(MockGetSessionInteractor());
    Get.put<GetAuthenticatedAccountInteractor>(
      MockGetAuthenticatedAccountInteractor(),
    );
    Get.put<UpdateAccountCacheInteractor>(MockUpdateAccountCacheInteractor());
    Get.put<GetOidcUserInfoInteractor>(MockGetOidcUserInfoInteractor());
    Get.put<BeforeReconnectManager>(MockBeforeReconnectManager());
    Get.put<ManageAccountDashBoardController>(_dashboardController);
    Get.testMode = true;
  });

  setUp(() {
    reset(_getAllIdentitiesInteractor);
    reset(_createNewIdentityInteractor);
    reset(_editIdentityInteractor);
    reset(_saveIdentityCacheInteractor);
    when(_dashboardController.accountId).thenReturn(Rxn(accountId));
    when(_dashboardController.sessionCurrent)
        .thenReturn(SessionFixtures.aliceSession);
    when(_dashboardController.ownEmailAddress).thenReturn(RxString(''));
    when(
      _getAllIdentitiesInteractor.execute(
        any,
        any,
        properties: anyNamed('properties'),
      ),
    ).thenAnswer((_) => const Stream.empty());
    when(_createNewIdentityInteractor.execute(any, any, any))
        .thenAnswer((_) => const Stream.empty());
    when(_editIdentityInteractor.execute(any, any, any))
        .thenAnswer((_) => const Stream.empty());

    removeIdentityCacheInteractor = MockRemoveIdentityCacheOnWebInteractor();
    when(removeIdentityCacheInteractor.execute())
        .thenAnswer((_) => const Stream.empty());
    Get.put<RemoveIdentityCacheOnWebInteractor>(
      removeIdentityCacheInteractor,
      tag: BindingTag.restoreIdentityCacheInteractorBindingsTag,
    );

    controller = _IdentitiesControllerWithFakeCreator();
  });

  tearDown(() {
    Get.delete<RemoveIdentityCacheOnWebInteractor>(
      tag: BindingTag.restoreIdentityCacheInteractorBindingsTag,
    );
  });

  void stubCreate(Either<Failure, Success> result) => when(
    _createNewIdentityInteractor.execute(any, any, any),
  ).thenAnswer((_) => Stream.value(result));

  Future<void> verifyDraftSavedOnReconnect({required bool saved}) async {
    await controller.onBeforeReconnect();
    if (saved) {
      verify(
        _saveIdentityCacheInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      ).called(1);
    } else {
      verifyNever(
        _saveIdentityCacheInteractor.execute(
          any,
          any,
          identityCache: anyNamed('identityCache'),
        ),
      );
    }
  }

  group('when a re-login starts after the identity creator was saved', () {
    test('should not save the created identity as a draft '
        'when the creation succeeded', () async {
      stubCreate(Right(CreateNewIdentitySuccess(existingIdentity)));
      controller.creatorResult = createRequest;

      controller.goToCreateNewIdentity(_FakeBuildContext());
      await pumpEventQueue();

      await verifyDraftSavedOnReconnect(saved: false);
    });

    test('should not save the edited identity as a draft '
        'when the edit succeeded', () async {
      when(_editIdentityInteractor.execute(any, any, any)).thenAnswer(
        (_) => Stream.value(Right(EditIdentitySuccess(existingIdentity.id!))),
      );
      controller.creatorResult = editRequest;

      controller.goToEditIdentity(_FakeBuildContext(), existingIdentity);
      await pumpEventQueue();

      await verifyDraftSavedOnReconnect(saved: false);
    });

    test('should save the request as a draft '
        'when the creation failed', () async {
      stubCreate(Left(CreateNewIdentityFailure(Exception())));
      controller.creatorResult = createRequest;

      controller.goToCreateNewIdentity(_FakeBuildContext());
      await pumpEventQueue();

      await verifyDraftSavedOnReconnect(saved: true);
    });
  });

  group('when a draft is restored after a reload', () {
    GetIdentityCacheOnWebSuccess draftOf(
      IdentityActionType actionType,
      Identity identity,
    ) => GetIdentityCacheOnWebSuccess(
      IdentityCache(
        identity: identity,
        identityActionType: actionType,
        isDefault: null,
        publicAssetsInIdentityArguments: null,
      ),
    );

    void loadIdentities() => controller.handleSuccessViewState(
      GetAllIdentitiesSuccess([existingIdentity], null),
    );

    final deletedIdentity = Identity(
      id: IdentityId(Id('deleted')),
      name: 'Deleted',
      mayDelete: true,
    );

    test('should drop an edit draft without opening it '
        'when its identity no longer exists', () async {
      loadIdentities();

      controller.handleSuccessViewState(
        draftOf(IdentityActionType.edit, deletedIdentity),
      );
      await pumpEventQueue();

      expect(controller.openedArguments, isEmpty);
      verify(removeIdentityCacheInteractor.execute()).called(1);
    });

    test('should drop an edit draft without opening it '
        'when its identity is missing from identities loaded afterwards',
        () async {
      controller.handleSuccessViewState(
        draftOf(IdentityActionType.edit, deletedIdentity),
      );
      await pumpEventQueue();
      expect(controller.openedArguments, isEmpty);

      loadIdentities();
      await pumpEventQueue();

      expect(controller.openedArguments, isEmpty);
      verify(removeIdentityCacheInteractor.execute()).called(1);
    });

    test('should open an edit draft '
        'when its identity is loaded afterwards', () async {
      controller.creatorResult = editRequest;
      controller.handleSuccessViewState(
        draftOf(IdentityActionType.edit, existingIdentity),
      );
      await pumpEventQueue();
      expect(controller.openedArguments, isEmpty);

      loadIdentities();
      await pumpEventQueue();

      expect(controller.openedArguments.single.identity, existingIdentity);
      verifyNever(removeIdentityCacheInteractor.execute());
    });

    test('should open a create draft '
        'before the identities are loaded', () async {
      controller.creatorResult = createRequest;

      controller.handleSuccessViewState(
        draftOf(IdentityActionType.create, Identity(name: 'New identity')),
      );
      await pumpEventQueue();

      expect(
        controller.openedArguments.single.actionType,
        IdentityActionType.create,
      );
    });
  });
}
