import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/main/deep_links/deep_link_callback_action_define.dart';
import 'package:tmail_ui_user/main/deep_links/deep_links_manager.dart';
import 'package:tmail_ui_user/main/deep_links/open_app_deep_link_data.dart';

import '../../../fixtures/account_fixtures.dart';
import '../../../fixtures/delegation_fixtures.dart';
import '../../../fixtures/oidc_fixtures.dart';
import '../../../fixtures/session_fixtures.dart';
import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/account/authentication_type.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/cleanup/domain/usecases/cleanup_email_cache_interactor.dart';
import 'package:tmail_ui_user/features/cleanup/domain/usecases/cleanup_recent_login_url_cache_interactor.dart';
import 'package:tmail_ui_user/features/cleanup/domain/usecases/cleanup_recent_login_username_interactor.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource/last_shown_account_store_impl.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/last_shown_account_store.dart';
import 'package:tmail_ui_user/features/home/domain/state/auto_sign_in_via_deep_link_state.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/home/presentation/home_controller.dart';
import 'package:tmail_ui_user/features/home/presentation/home_view.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/state/get_stored_token_oidc_state.dart';
import 'package:tmail_ui_user/features/login/domain/state/update_authentication_account_state.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/authenticate_oidc_on_browser_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/check_oidc_is_available_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_configuration_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/remove_auth_destination_url_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/login/presentation/model/login_navigate_arguments.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/pages/app_pages.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:tmail_ui_user/main/utils/email_receive_manager.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import 'home_controller_test.mocks.dart';

@GenerateNiceMocks([
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<CleanupEmailCacheInteractor>(),
  MockSpec<CleanupRecentLoginUrlCacheInteractor>(),
  MockSpec<CleanupRecentLoginUsernameCacheInteractor>(),
  MockSpec<CheckOIDCIsAvailableInteractor>(),
  MockSpec<GetOIDCConfigurationInteractor>(),
  MockSpec<AuthenticateOidcOnBrowserInteractor>(),
  MockSpec<RemoveAuthDestinationUrlInteractor>(),
  MockSpec<EmailReceiveManager>(),
  MockSpec<GetSessionInteractor>(),
  MockSpec<GetAuthenticatedAccountInteractor>(),
  MockSpec<UpdateAccountCacheInteractor>(),
  MockSpec<GetOidcUserInfoInteractor>(),
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<ToastManager>(),
  MockSpec<TwakeAppManager>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HomeController homeController;
  late MockCleanupEmailCacheInteractor cleanupEmailCacheInteractor;
  late MockEmailReceiveManager emailReceiveManager;
  late MockCleanupRecentLoginUrlCacheInteractor cleanupRecentLoginUrlCacheInteractor;
  late MockCleanupRecentLoginUsernameCacheInteractor cleanupRecentLoginUsernameCacheInteractor;
  late MockCheckOIDCIsAvailableInteractor checkOIDCIsAvailableInteractor;
  late MockGetOIDCConfigurationInteractor getOIDCConfigurationInteractor;
  late MockAuthenticateOidcOnBrowserInteractor authenticateOidcOnBrowserInteractor;
  late MockRemoveAuthDestinationUrlInteractor removeAuthDestinationUrlInteractor;

  late MockGetSessionInteractor mockGetSessionInteractor;
  late MockGetAuthenticatedAccountInteractor mockGetAuthenticatedAccountInteractor;
  late MockUpdateAccountCacheInteractor mockUpdateAccountCacheInteractor;
  late MockGetOidcUserInfoInteractor mockGetOidcUserInfoInteractor;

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
    cleanupEmailCacheInteractor = MockCleanupEmailCacheInteractor();
    emailReceiveManager = MockEmailReceiveManager();
    cleanupRecentLoginUrlCacheInteractor = MockCleanupRecentLoginUrlCacheInteractor();
    cleanupRecentLoginUsernameCacheInteractor = MockCleanupRecentLoginUsernameCacheInteractor();
    checkOIDCIsAvailableInteractor = MockCheckOIDCIsAvailableInteractor();
    getOIDCConfigurationInteractor = MockGetOIDCConfigurationInteractor();
    authenticateOidcOnBrowserInteractor = MockAuthenticateOidcOnBrowserInteractor();
    removeAuthDestinationUrlInteractor = MockRemoveAuthDestinationUrlInteractor();
    // mock reloadable controller
    mockGetSessionInteractor = MockGetSessionInteractor();
    mockGetAuthenticatedAccountInteractor = MockGetAuthenticatedAccountInteractor();
    mockUpdateAccountCacheInteractor = MockUpdateAccountCacheInteractor();
    mockGetOidcUserInfoInteractor = MockGetOidcUserInfoInteractor();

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

    Get.put<GetSessionInteractor>(mockGetSessionInteractor);
    Get.put<GetAuthenticatedAccountInteractor>(mockGetAuthenticatedAccountInteractor);
    Get.put<UpdateAccountCacheInteractor>(mockUpdateAccountCacheInteractor);
    Get.put<GetOidcUserInfoInteractor>(mockGetOidcUserInfoInteractor);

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
    Get.testMode = true;

    homeController = HomeController(
      cleanupEmailCacheInteractor,
      emailReceiveManager,
      cleanupRecentLoginUrlCacheInteractor,
      cleanupRecentLoginUsernameCacheInteractor,
      checkOIDCIsAvailableInteractor,
      getOIDCConfigurationInteractor,
      authenticateOidcOnBrowserInteractor,
      removeAuthDestinationUrlInteractor,
    );
  });

  group("HomeController::onData test", () {
    test("WHEN onData receive `GetStoredTokenOidcFailure` "
      "THEN handleFailureViewState should be called", () {
      // Arrange
      final failure = Left<Failure, Success>(GetStoredTokenOidcFailure(Exception()));
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);

      // Act
      homeController.onData(failure);

      // Assert
      verifyNever(mockAppToast.showToastMessage(any, any));
      verifyNever(mockAppToast.showToastErrorMessage(any, any));
    });
  });

  group('HomeController::switch account from a sign-in link', () {
    late _SwitchRecordingDeepLinksManager deepLinksManager;
    late HomeController controller;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      deepLinksManager = _SwitchRecordingDeepLinksManager();
      Get.put<DeepLinksManager>(deepLinksManager);
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      when(mockGetSessionInteractor.execute()).thenAnswer(
        (_) => Stream.value(Right<Failure, Success>(GetSessionSuccess(SessionFixtures.aliceSession))));
      controller = HomeController(
        cleanupEmailCacheInteractor,
        emailReceiveManager,
        cleanupRecentLoginUrlCacheInteractor,
        cleanupRecentLoginUsernameCacheInteractor,
        checkOIDCIsAvailableInteractor,
        getOIDCConfigurationInteractor,
        authenticateOidcOnBrowserInteractor,
        removeAuthDestinationUrlInteractor,
      )..onInit();
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      Get.delete<DeepLinksManager>();
    });

    test('SHOULD complete the confirmed switch only after the link sign-in completed', () async {
      controller.handleSuccessViewState(GetStoredTokenOidcSuccess(
        Uri.parse('https://domain.com/jmap'),
        OIDCFixtures.tokenOidcNotExpiredYet,
        OIDCFixtures.oidcConfiguration,
        AccountFixtures.aliceAccount,
      ));
      await pumpEventQueue();
      final confirmSwitch = deepLinksManager.onConfirmLogoutCallback;
      expect(confirmSwitch, isNotNull);

      var isDone = false;
      final switchFuture = confirmSwitch!(deepLinksManager.link).then((_) => isDone = true);
      await pumpEventQueue();

      expect(deepLinksManager.autoSignInCalls, 1);
      expect(isDone, isFalse);

      deepLinksManager.signIn.complete();
      await switchFuture;
      expect(isDone, isTrue);
    });

    group('last shown account', () {
      final alice = SessionFixtures.aliceSession.username;
      late LastShownAccountStore store;

      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        store = LastShownAccountStoreImpl(await SharedPreferences.getInstance());
        Get.put<LastShownAccountStore>(store);
        addTearDown(() => Get.delete<LastShownAccountStore>());
        await store.save(alice, DelegationFixtures.bobAccountId);
        when(mockUpdateAccountCacheInteractor.execute(
          session: anyNamed('session'),
          baseUrl: anyNamed('baseUrl'),
        )).thenAnswer((invocation) => Stream.value(Right<Failure, Success>(UpdateAccountCacheSuccess(
          session: invocation.namedArguments[#session] as Session,
          apiUrl: 'https://domain.com/jmap',
        ))));
      });

      test('is forgotten on a sign-in from a link so the app starts on mine', () async {
        controller.handleSuccessViewState(GetStoredTokenOidcSuccess(
          Uri.parse('https://domain.com/jmap'),
          OIDCFixtures.tokenOidcNotExpiredYet,
          OIDCFixtures.oidcConfiguration,
          AccountFixtures.aliceAccount,
        ));
        await pumpEventQueue();
        final switchFuture = deepLinksManager.onConfirmLogoutCallback!(deepLinksManager.link);
        await pumpEventQueue();
        deepLinksManager.onAutoSignInSuccessCallback!(AutoSignInViaDeepLinkSuccess(
          OIDCFixtures.tokenOidcNotExpiredYet,
          Uri.parse('https://domain.com/jmap'),
          OIDCFixtures.oidcConfiguration,
        ));
        deepLinksManager.signIn.complete();
        await switchFuture;
        await pumpEventQueue();

        expect(store.read(alice), isNull);
      });

      test('should be kept on a start with stored credentials', () async {
        await controller.handleReloaded(SessionFixtures.aliceSession);

        expect(store.read(alice), DelegationFixtures.bobAccountId);
      });
    });
  });

  group('HomeController::onReady startup timing', () {
    late HomeController startupController;
    late MockCachingManager startupCachingManager;

    setUp(() {
      // Controllers of earlier tests run onReady on the first pump, so they must not share this mock.
      startupCachingManager = MockCachingManager();
      Get.replace<CachingManager>(startupCachingManager);
      // Stop before migrations so these tests only observe startup timing.
      when(
        startupCachingManager.getLatestVersion(),
      ).thenAnswer((_) => Completer<int?>().future);
      startupController = HomeController(
        cleanupEmailCacheInteractor,
        emailReceiveManager,
        cleanupRecentLoginUrlCacheInteractor,
        cleanupRecentLoginUsernameCacheInteractor,
        checkOIDCIsAvailableInteractor,
        getOIDCConfigurationInteractor,
        authenticateOidcOnBrowserInteractor,
        removeAuthDestinationUrlInteractor,
      );
    });

    tearDown(() {
      startupController.onClose();
      Get.replace<CachingManager>(mockCachingManager);
      PlatformInfo.isTestingForWeb = false;
    });

    testWidgets(
      'starts immediately on Android',
      (tester) async {
        startupController.onReady();
        await tester.pump();

        verify(startupCachingManager.getLatestVersion()).called(1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'signs in the account handed over by the dashboard on Android '
      'instead of starting with the cached account',
      (tester) async {
        addTearDown(() => Get.routing.args = null);
        clearInteractions(mockGetSessionInteractor);
        when(mockGetSessionInteractor.execute()).thenAnswer((_) => const Stream.empty());
        await tester.pumpWidget(GetMaterialApp(
          initialRoute: AppRoutes.dashboard,
          getPages: [
            GetPage(name: AppRoutes.dashboard, page: () => const SizedBox.shrink()),
            GetPage(
              name: AppRoutes.home,
              page: () => const HomeView(),
              binding: BindingsBuilder(() => Get.lazyPut<HomeController>(() => startupController)),
            ),
          ],
        ));

        pushAndPopAll(
          AppRoutes.home,
          arguments: LoginNavigateArguments.autoSignIn(
            autoSignInViaDeepLinkSuccess: AutoSignInViaDeepLinkSuccess(
              OIDCFixtures.tokenOidcNotExpiredYet,
              Uri.parse('https://domain.com/jmap'),
              OIDCFixtures.oidcConfiguration,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        verify(mockGetSessionInteractor.execute()).called(1);
        verifyNever(startupCachingManager.getLatestVersion());
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'keeps the controller of the reopened dashboard alive '
      'when the session is ready before the Home transition ends',
      (tester) async {
        addTearDown(() => Get.routing.args = null);
        // GetX keeps the pages of earlier tests, which would hide the Home page under test.
        Get.clearRouteTree();
        addTearDown(Get.clearRouteTree);
        when(mockGetSessionInteractor.execute()).thenAnswer((_) =>
          Stream.value(Right<Failure, Success>(GetSessionSuccess(SessionFixtures.aliceSession))));
        when(mockUpdateAccountCacheInteractor.execute(
          session: anyNamed('session'),
          baseUrl: anyNamed('baseUrl'),
        )).thenAnswer((invocation) => Stream.value(Right<Failure, Success>(UpdateAccountCacheSuccess(
          session: invocation.namedArguments[#session] as Session,
          apiUrl: 'https://domain.com/jmap',
        ))));
        final dashboards = <_DashboardController>[];
        await tester.pumpWidget(GetMaterialApp(
          initialRoute: AppRoutes.dashboard,
          getPages: [
            GetPage(
              name: AppRoutes.dashboard,
              page: () => const SizedBox.shrink(),
              binding: BindingsBuilder(() => dashboards.add(Get.put(_DashboardController()))),
            ),
            AppPages.pages.firstWhere((page) => page.name == AppRoutes.home).copy(
              binding: BindingsBuilder(() => Get.lazyPut<HomeController>(() => startupController)),
            ),
          ],
        ));

        pushAndPopAll(
          AppRoutes.home,
          arguments: LoginNavigateArguments.autoSignIn(
            autoSignInViaDeepLinkSuccess: AutoSignInViaDeepLinkSuccess(
              OIDCFixtures.tokenOidcNotExpiredYet,
              Uri.parse('https://domain.com/jmap'),
              OIDCFixtures.oidcConfiguration,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(Get.currentRoute, AppRoutes.dashboard);
        expect(dashboards.map((dashboard) => dashboard.isClosed), [true, false]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'starts immediately on the web, including iOS browsers',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;

        startupController.onReady();
        await tester.pump();

        verify(startupCachingManager.getLatestVersion()).called(1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'preserves the two-second iOS welcome animation',
      (tester) async {
        startupController.onReady();
        await tester.pump(const Duration(milliseconds: 1999));
        verifyNever(startupCachingManager.getLatestVersion());

        await tester.pump(const Duration(milliseconds: 1));
        verify(startupCachingManager.getLatestVersion()).called(1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

class _DashboardController extends GetxController {}

/// Hands Home a sign-in link, keeps its switch callback, and holds the link
/// sign-in until the test completes [signIn].
class _SwitchRecordingDeepLinksManager extends DeepLinksManager {
  final link = OpenAppDeepLinkData(
    registrationUrl: 'https://sign-up.twake.app',
    jmapUrl: 'https://jmap.twake.app',
    username: 'bob@twake.app',
    accessToken: 'token-1',
  );
  final signIn = Completer<void>();
  OnDeepLinkConfirmLogoutCallback<OpenAppDeepLinkData>? onConfirmLogoutCallback;
  OnAutoSignInViaDeepLinkSuccessCallback? onAutoSignInSuccessCallback;
  int autoSignInCalls = 0;

  @override
  Future<void> handleDeepLinksWhenAppTerminated({
    required OnDeepLinkSuccessCallback onSuccessCallback,
    required OnDeepLinkFailureCallback onFailureCallback,
  }) async => onSuccessCallback(link);

  @override
  Future<void> handleOpenAppDeepLinks({
    required OpenAppDeepLinkData openAppDeepLinkData,
    OnDeepLinkFailureCallback? onFailureCallback,
    OnAutoSignInViaDeepLinkSuccessCallback? onAutoSignInSuccessCallback,
    OnDeepLinkConfirmLogoutCallback<OpenAppDeepLinkData>? onConfirmLogoutCallback,
    UserName? username,
    bool isSignedIn = true,
    bool Function()? isCallerActive,
  }) async {
    this.onConfirmLogoutCallback = onConfirmLogoutCallback;
  }

  @override
  Future<void> autoSignInViaDeepLink({
    required OpenAppDeepLinkData openAppDeepLinkData,
    required OnAutoSignInViaDeepLinkSuccessCallback onAutoSignInSuccessCallback,
    required OnDeepLinkFailureCallback onFailureCallback,
  }) {
    autoSignInCalls++;
    this.onAutoSignInSuccessCallback = onAutoSignInSuccessCallback;
    return signIn.future;
  }
}
