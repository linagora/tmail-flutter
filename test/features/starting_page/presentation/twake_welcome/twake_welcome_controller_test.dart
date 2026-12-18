import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/account/authentication_type.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/starting_page/domain/usecase/sign_in_twake_workplace_interactor.dart';
import 'package:tmail_ui_user/features/starting_page/domain/usecase/sign_up_twake_workplace_interactor.dart';
import 'package:tmail_ui_user/features/starting_page/presentation/twake_welcome/twake_welcome_controller.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import 'twake_welcome_controller_test.mocks.dart';

class _TestTwakeWelcomeController extends TwakeWelcomeController {
  _TestTwakeWelcomeController(super.signIn, super.signUp);

  int badCredentialsCalls = 0;
  int refreshTokenFailedCalls = 0;

  @override
  void handleBadCredentialsException() => badCredentialsCalls++;

  @override
  void handleRefreshTokenFailedException() => refreshTokenFailedCalls++;
}

@GenerateNiceMocks([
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
  MockSpec<GetSessionInteractor>(),
  MockSpec<GetAuthenticatedAccountInteractor>(),
  MockSpec<UpdateAccountCacheInteractor>(),
  MockSpec<GetOidcUserInfoInteractor>(),
  MockSpec<SignInTwakeWorkplaceInteractor>(),
  MockSpec<SignUpTwakeWorkplaceInteractor>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestTwakeWelcomeController controller;
  late MockAuthorizationInterceptors authorizationInterceptors;

  setUpAll(() {
    authorizationInterceptors = MockAuthorizationInterceptors();
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    Get.put<AuthorizationInterceptors>(authorizationInterceptors);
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
    Get.put<TwakeAppManager>(MockTwakeAppManager());
    Get.put<GetSessionInteractor>(MockGetSessionInteractor());
    Get.put<GetAuthenticatedAccountInteractor>(MockGetAuthenticatedAccountInteractor());
    Get.put<UpdateAccountCacheInteractor>(MockUpdateAccountCacheInteractor());
    Get.put<GetOidcUserInfoInteractor>(MockGetOidcUserInfoInteractor());

    Get.testMode = true;
    controller = _TestTwakeWelcomeController(
      MockSignInTwakeWorkplaceInteractor(),
      MockSignUpTwakeWorkplaceInteractor(),
    );
  });

  setUp(() {
    when(authorizationInterceptors.authenticationType)
        .thenReturn(AuthenticationType.none);
    controller.badCredentialsCalls = 0;
    controller.refreshTokenFailedCalls = 0;
  });

  tearDown(() => Get.routing.current = '');

  // The framework checks foundation overrides before tearDown, so reset inside the body.
  void mobileTest(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await tester.pumpWidget(
          GetMaterialApp(builder: FlutterSmartDialog.init(), home: const SizedBox()),
        );
        // Pumping the app resets the current route.
        Get.routing.current = AppRoutes.twakeWelcome;
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  group('TwakeWelcomeController::handleUrgentExceptionOnMobile', () {
    mobileTest('logs out when its own session load hits a dead refresh token', (_) async {
      final exception = RefreshTokenFailedException();
      controller.handleUrgentException(
        failure: GetSessionFailure(exception),
        exception: exception,
      );
      expect(controller.refreshTokenFailedCalls, 1);
      expect(controller.badCredentialsCalls, 0);
    });

    mobileTest('logs out when its own session load is rejected', (_) async {
      const exception = BadCredentialsException();
      controller.handleUrgentException(
        failure: GetSessionFailure(exception),
        exception: exception,
      );
      expect(controller.badCredentialsCalls, 1);
      expect(controller.refreshTokenFailedCalls, 0);
    });

    mobileTest('ignores a stale auth error that is not its own session load', (_) async {
      controller.handleUrgentException(exception: const BadCredentialsException());
      expect(controller.badCredentialsCalls, 0);
      expect(controller.refreshTokenFailedCalls, 0);
    });
  });
}
