import 'dart:async';

import 'package:contact/contact/model/autocomplete_capability.dart';
import 'package:contact/contact/model/capability_contact.dart';
import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/services.dart' show PlatformException;
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/features/login/data/network/config/oidc_constant.dart';
import 'package:tmail_ui_user/features/login/domain/exceptions/logout_exception.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/log_out_oidc_state.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart' hide State;
// The platform interface is reached through `workplace`, which owns the dependency.
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/empty_capability.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/account/authentication_type.dart';
import 'package:tmail_ui_user/features/base/base_controller.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/base/sentry_session_cleanup.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/utils/session_storage_manager.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/sign_in_email_link.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/ended_delegation_cleanup.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/ended_delegation_store.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/account_not_found_reporter.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/main/exceptions/remote/remote_exception.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_attachment_enabled_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_ecosystem_notifier.dart';
import 'package:tmail_ui_user/main/bindings/session_end/session_end_bindings.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/linagora_ecosystem_handler_registry.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/drive_attachment_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/workplace_fqdn_ecosystem_handler.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/features/caching/session_end/cache_session_prepare.dart';
import 'package:tmail_ui_user/features/login/domain/state/delete_authority_oidc_state.dart';
import 'package:tmail_ui_user/features/login/domain/state/delete_credential_state.dart';
import 'package:tmail_ui_user/features/login/presentation/session_end/credentials_session_teardown.dart';
import 'package:tmail_ui_user/features/composer/presentation/session_end/web_composer_session_prepare.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view_web.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/repository/composer_cache_repository.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_all_composer_cache_interactor.dart';

import '../../fixtures/account_fixtures.dart';
import '../../fixtures/capturing_log_handler.dart';
import '../../fixtures/active_account_source_fixtures.dart';
import '../../fixtures/delegation_fixtures.dart';
import '../../fixtures/session_fixtures.dart';
import '../../fixtures/sign_in_email_link_fixtures.dart';
import 'base_controller_test.mocks.dart';

class MockBaseController extends BaseController {

  bool isUrgentExceptionEnable = false;
  bool isErrorViewStateEnable = false;
  int logoutCalls = 0;

  /// Shared with the before-reconnect stub so a test can assert the ordering.
  final List<String> events = [];

  void resetState() {
     isUrgentExceptionEnable = false;
     isErrorViewStateEnable = false;
     logoutCalls = 0;
     events.clear();
  }

  // Records the forced logout instead of clearing storage and routing.
  @override
  Future<void> clearDataAndGoToLoginPage() async {
    logoutCalls++;
    events.add('logout');
  }

  @override
  void handleErrorViewState(Object error, StackTrace stackTrace) {
    super.handleErrorViewState(error, stackTrace);
    isErrorViewStateEnable = true;
  }

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) {
    super.handleUrgentException(failure: failure, exception: exception);
    isUrgentExceptionEnable = true;
  }
}

class _CountingAccountNotFoundReporter implements AccountNotFoundReporter {
  int reports = 0;

  @override
  void reportAccountNotFound() => reports++;
}

class _MethodFailure extends FeatureFailure {
  _MethodFailure(Object exception) : super(exception: exception);
}

class FakeComposerCacheRepository extends Fake implements ComposerCacheRepository {
  FakeComposerCacheRepository(this.events, {this.error});

  final List<String> events;
  final Object? error;
  ({AccountId accountId, UserName userName})? removedFor;

  @override
  Future<void> removeAllComposerCache(AccountId accountId, UserName userName) async {
    events.add('removeAllComposerCache');
    removedFor = (accountId: accountId, userName: userName);
    if (error != null) throw error!;
  }
}

class _SnapshotStore implements EndedDelegationStore {
  _SnapshotStore(this.events);

  final List<String> events;
  AccountId? personalAccountId;
  UserName? userName;

  @override
  Future<void> removeDelegatedComposerSnapshots({
    required UserName userName,
    required AccountId personalAccountId,
  }) async {
    events.add('snapshots');
    this.userName = userName;
    this.personalAccountId = personalAccountId;
  }

  @override
  Future<Set<AccountId>> storedAccountIds({
    required UserName userName,
    required AccountId personalAccountId,
  }) async => {};

  @override
  Future<StoredDelegatedAccount> describe(UserName userName, AccountId accountId) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({
    required UserName userName,
    required AccountId personalAccountId,
    required AccountId accountId,
    AccountListedAgain? isListedAgain,
  }) {
    throw UnimplementedError();
  }
}

class _CountingEcosystemHandler implements LinagoraEcosystemHandler {
  int cleared = 0;

  @override
  void onEcosystemLoaded(LinagoraEcosystem ecosystem) {}

  @override
  void onEcosystemCleared() => cleared++;
}

class SomeOtherException extends RemoteException {
  const SomeOtherException();

  @override
  String get exceptionName => 'SomeOtherException';
}

class _TestSentrySessionCleanup implements SentrySessionCleanup {
  int calls = 0;
  Future<void>? pendingCleanup;
  Object? error;
  void Function()? onCleanup;

  @override
  Future<void> clearForSessionEnd() async {
    calls++;
    onCleanup?.call();
    final cleanupError = error;
    if (cleanupError != null) throw cleanupError;
    await pendingCleanup;
  }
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
  MockSpec<BeforeReconnectManager>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockBaseController mockBaseController;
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
  late MockBeforeReconnectManager mockBeforeReconnectManager;

  setUpAll(() {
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
    mockBeforeReconnectManager = MockBeforeReconnectManager();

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
    Get.put<BeforeReconnectManager>(mockBeforeReconnectManager);
    Get.testMode = true;
    SessionEndBindings().dependencies();

    mockBaseController = MockBaseController();
  });

  group('BaseController::validateUrgentException', () {
    test('should return true when exception is NoNetworkError', () {
      expect(mockBaseController.validateUrgentException(const NoNetworkError()), isTrue);
    });

    test('should return true when exception is BadCredentialsException', () {
      expect(mockBaseController.validateUrgentException(const BadCredentialsException()), isTrue);
    });

    test('should return false when exception is CredentialRevokedException', () {
      expect(mockBaseController.validateUrgentException(const CredentialRevokedException()), isFalse);
    });

    test('should return true when exception is ConnectionError', () {
      expect(mockBaseController.validateUrgentException(const ConnectionError()), isTrue);
    });

    test('should return true when exception is RefreshTokenFailedException', () {
      expect(mockBaseController.validateUrgentException(RefreshTokenFailedException()), isTrue);
    });

    test('should return false when exception is SomeOtherException', () {
      expect(mockBaseController.validateUrgentException(const SomeOtherException()), isFalse);
    });

    test('should return false when exception is null', () {
      expect(mockBaseController.validateUrgentException(null), isFalse);
    });

    test('should return false when exceptions are other types', () {
      expect(mockBaseController.validateUrgentException('StringException'), isFalse);
      expect(mockBaseController.validateUrgentException(123), isFalse);
      expect(mockBaseController.validateUrgentException(Object()), isFalse);
    });
  });

  group('BaseController::onError', () {
    test('handleUrgentException should called when error is NoNetworkError', () {
      // arrange
      const error = NoNetworkError();
      final stackTrace = StackTrace.current;

      // act
      mockBaseController.resetState();
      mockBaseController.onError(error, stackTrace);

      // assert
      expect(mockBaseController.isUrgentExceptionEnable, true);
      expect(mockBaseController.isErrorViewStateEnable, false);
    });

    test('handleUrgentException should called when error is BadCredentialsException', () {
      // arrange
      const error = BadCredentialsException();
      final stackTrace = StackTrace.current;

      // act
      mockBaseController.resetState();
      mockBaseController.onError(error, stackTrace);

      // assert
      expect(mockBaseController.isUrgentExceptionEnable, true);
      expect(mockBaseController.isErrorViewStateEnable, false);
    });

    test('handleUrgentException should called when error is ConnectionError', () {
      // arrange
      const error = ConnectionError();
      final stackTrace = StackTrace.current;

      // act
      mockBaseController.resetState();
      mockBaseController.onError(error, stackTrace);

      // assert
      expect(mockBaseController.isUrgentExceptionEnable, true);
      expect(mockBaseController.isErrorViewStateEnable, false);
    });

    test('handleUrgentException should called when error is RefreshTokenFailedException', () {
      // arrange
      final error = RefreshTokenFailedException();
      final stackTrace = StackTrace.current;

      // act
      mockBaseController.resetState();
      mockBaseController.onError(error, stackTrace);

      // assert
      expect(mockBaseController.isUrgentExceptionEnable, true);
      expect(mockBaseController.isErrorViewStateEnable, false);
    });

    test('handleErrorViewState should called when error is SomeOtherException', () {
      // arrange
      const error = SomeOtherException();
      final stackTrace = StackTrace.current;

      // act
      mockBaseController.resetState();
      mockBaseController.onError(error, stackTrace);

      // assert
      expect(mockBaseController.isErrorViewStateEnable, true);
      expect(mockBaseController.isUrgentExceptionEnable, false);
    });
  });

  group('BaseController reports accountNotFound', () {
    final accountNotFound = MethodLevelErrors(ErrorMethodResponse.accountNotFound);
    late _CountingAccountNotFoundReporter reporter;

    setUp(() {
      reporter = _CountingAccountNotFoundReporter();
      Get.put<AccountNotFoundReporter>(reporter);
    });

    tearDown(() => Get.delete<AccountNotFoundReporter>());

    test('from an error a stream throws', () {
      mockBaseController.onError(accountNotFound, StackTrace.current);

      expect(reporter.reports, 1);
    });

    test('from a failure a stream emits', () {
      mockBaseController.onData(Left(_MethodFailure(accountNotFound)));

      expect(reporter.reports, 1);
    });

    test('SHOULD NOT report another error or failure', () {
      final otherError = MethodLevelErrors(ErrorMethodResponse.accountNotSupportedByMethod);

      mockBaseController.onError(otherError, StackTrace.current);
      mockBaseController.onData(Left(_MethodFailure(otherError)));

      expect(reporter.reports, 0);
    });
  });

  // Forced logout after a rejected OIDC refresh — the path every
  // RefreshTokenFailedException ends in, whether it came from the JMAP
  // interceptor or from a Drive token refresh.
  group('BaseController::handleRefreshTokenFailedException', () {
    setUp(() {
      mockBaseController.resetState();
      clearInteractions(mockTwakeAppManager);
      clearInteractions(mockBeforeReconnectManager);
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
    });

    test(
      'web with a composer open: saves via before-reconnect listeners, '
      'suppresses the browser prompt, then logs out',
      () async {
        PlatformInfo.isTestingForWeb = true;
        when(mockTwakeAppManager.hasComposer).thenReturn(true);

        // Yields before recording, so dropping the await in production would
        // land 'logout' first and fail the ordering assertion below.
        when(mockBeforeReconnectManager.executeBeforeReconnectListeners())
            .thenAnswer((_) async {
          await Future<void>.delayed(Duration.zero);
          mockBaseController.events.add('listeners');
        });

        mockBaseController.handleUrgentException(exception: RefreshTokenFailedException());
        await pumpEventQueue();

        verifyInOrder([
          mockTwakeAppManager.setExecutingBeforeReconnect(true),
          mockBeforeReconnectManager.executeBeforeReconnectListeners(),
        ]);
        expect(mockBaseController.logoutCalls, 1);
        // Logout must not start before the draft save finishes, or it is lost.
        expect(mockBaseController.events, ['listeners', 'logout']);
      },
    );

    test('web without a composer: logs out directly, no before-reconnect', () async {
      PlatformInfo.isTestingForWeb = true;
      when(mockTwakeAppManager.hasComposer).thenReturn(false);

      mockBaseController.handleUrgentException(exception: RefreshTokenFailedException());
      await pumpEventQueue();

      verifyNever(mockTwakeAppManager.setExecutingBeforeReconnect(any));
      verifyNever(mockBeforeReconnectManager.executeBeforeReconnectListeners());
      expect(mockBaseController.logoutCalls, 1);
    });

    test('mobile with a composer open: logs out directly, no before-reconnect', () async {
      when(mockTwakeAppManager.hasComposer).thenReturn(true);

      mockBaseController.handleUrgentException(exception: RefreshTokenFailedException());
      await pumpEventQueue();

      verifyNever(mockTwakeAppManager.setExecutingBeforeReconnect(any));
      verifyNever(mockBeforeReconnectManager.executeBeforeReconnectListeners());
      expect(mockBaseController.logoutCalls, 1);
    });
  });

  group('BaseController::handleUrgentExceptionOnMobile on sign-in routes', () {
    setUp(() {
      mockBaseController.resetState();
      when(mockTwakeAppManager.hasComposer).thenReturn(false);
      when(mockAuthorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.none);
      addTearDown(() => Get.routing.current = '');
    });

    for (final route in [AppRoutes.login, AppRoutes.twakeWelcome]) {
      test('ignores a stale BadCredentialsException on $route', () async {
        Get.routing.current = route;
        mockBaseController.handleUrgentException(exception: const BadCredentialsException());
        await pumpEventQueue();
        expect(mockBaseController.logoutCalls, 0);
      });

      test('ignores a stale RefreshTokenFailedException on $route', () async {
        Get.routing.current = route;
        mockBaseController.handleUrgentException(exception: RefreshTokenFailedException());
        await pumpEventQueue();
        expect(mockBaseController.logoutCalls, 0);
      });
    }

    for (final type in [AuthenticationType.basic, AuthenticationType.oidc]) {
      test('still logs out on a rejected $type sign-in whose credentials are set', () async {
        when(mockAuthorizationInterceptors.authenticationType).thenReturn(type);
        Get.routing.current = AppRoutes.twakeWelcome;
        mockBaseController.handleUrgentException(exception: const BadCredentialsException());
        await pumpEventQueue();
        expect(mockBaseController.logoutCalls, 1);
      });
    }

    test('still logs out when the sign-in session load hits a dead refresh token', () async {
      Get.routing.current = AppRoutes.twakeWelcome;
      final exception = RefreshTokenFailedException();
      mockBaseController.handleUrgentException(
        failure: GetSessionFailure(exception),
        exception: exception,
      );
      await pumpEventQueue();
      expect(mockBaseController.logoutCalls, 1);
    });

    test('still logs out on BadCredentialsException outside sign-in routes', () async {
      Get.routing.current = AppRoutes.dashboard;
      mockBaseController.handleUrgentException(exception: const BadCredentialsException());
      await pumpEventQueue();
      expect(mockBaseController.logoutCalls, 1);
    });
  });

  group('BaseController::clearAllData', () {
    late _TestSentrySessionCleanup sentrySessionCleanup;

    setUp(() {
      sentrySessionCleanup = _TestSentrySessionCleanup();
      Get.put<SentrySessionCleanup>(sentrySessionCleanup);
      addTearDown(() => Get.delete<SentrySessionCleanup>());
      clearInteractions(mockTwakeAppManager);
      clearInteractions(mockCachingManager);
      clearInteractions(mockLanguageCacheManager);
      clearInteractions(mockDeleteAuthorityOidcInteractor);
      clearInteractions(mockDeleteCredentialInteractor);
      // Unstubbed, the nice mocks return a fake Either that the credentials
      // teardown cannot fold, so every test would take its failure path.
      when(mockDeleteCredentialInteractor.execute())
          .thenAnswer((_) async => Right(DeleteCredentialSuccess()));
      when(mockDeleteAuthorityOidcInteractor.execute())
          .thenAnswer((_) async => Right(DeleteAuthorityOidcSuccess()));
      when(mockTwakeAppManager.runClearDataOnce(any)).thenAnswer(
        (invocation) => (invocation.positionalArguments[0] as Future<void> Function())());
    });

    test('OIDC session: deletes via deleteAuthorityOidcInteractor, not deleteCredentialInteractor', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);

      await mockBaseController.clearAllData();

      verify(mockDeleteAuthorityOidcInteractor.execute()).called(1);
      verifyNever(mockDeleteCredentialInteractor.execute());
    });

    test('clears the Workplace user info', () async {
      when(mockAuthorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.basic);

      await mockBaseController.clearAllData();

      verify(mockTwakeAppManager.clearOidcUserInfo()).called(1);
    });

    test('resets the Drive flag and the Workplace FQDN fallback '
        'that the ecosystem handlers set', () async {
      when(mockAuthorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.basic);
      // These handlers are the only writers of both values, registered by the
      // dashboard before the ecosystem first loads.
      final registry = appProviderContainer.read(linagoraEcosystemHandlerRegistryProvider);
      registry
        ..register(DriveAttachmentEcosystemHandler())
        ..register(WorkplaceFqdnEcosystemHandler(
          ref: registry.ref,
          resolveOwnerEmail: () => null,
        ));
      appProviderContainer
          .read(driveAttachmentEnabledProvider.notifier)
          .setEnabled(false);
      appProviderContainer
          .read(workplaceFqdnEcosystemProvider.notifier)
          .setFqdn('ecosystem.example.com');

      await mockBaseController.clearAllData();

      expect(appProviderContainer.read(workplaceFqdnEcosystemProvider), isNull);
      expect(appProviderContainer.read(driveAttachmentEnabledProvider), isTrue);
    });

    test('waits for Sentry session cleanup before clearing account data', () async {
      final cleanupCompleter = Completer<void>();
      sentrySessionCleanup.pendingCleanup = cleanupCompleter.future;
      when(mockAuthorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.basic);

      final clearAllData = mockBaseController.clearAllData();
      await pumpEventQueue();

      expect(sentrySessionCleanup.calls, 1);
      verifyNever(mockDeleteCredentialInteractor.execute());
      verifyNever(mockCachingManager.clearAllOrThrow());

      cleanupCompleter.complete();
      await clearAllData;

      verify(mockDeleteCredentialInteractor.execute()).called(1);
      verify(mockCachingManager.clearAllOrThrow()).called(1);
    });

    test('continues clearing account data when Sentry cleanup fails', () async {
      sentrySessionCleanup.error = StateError('cleanup failed');
      when(mockAuthorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.basic);

      await mockBaseController.clearAllData();

      expect(sentrySessionCleanup.calls, 1);
      verify(mockDeleteCredentialInteractor.execute()).called(1);
      verify(mockCachingManager.clearAllOrThrow()).called(1);
    });

    test('basic session: deletes via deleteCredentialInteractor, not deleteAuthorityOidcInteractor', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);

      await mockBaseController.clearAllData();

      verify(mockDeleteCredentialInteractor.execute()).called(1);
      verifyNever(mockDeleteAuthorityOidcInteractor.execute());
    });

    test('forgets the shown account, so the next user never starts on it', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      final source = ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );
      addTearDown(ActiveAccountSourceFixtures.unregister);

      await mockBaseController.clearAllData();

      expect(source.activeAccount, isNull);
    });

    test('still clears account data when no dashboard is open', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);

      await mockBaseController.clearAllData();

      expect(Get.isRegistered<ActiveAccountWriter>(), isFalse);
      verify(mockCachingManager.clearAllOrThrow()).called(1);
    });

    test('tears down in order: session, Sentry, credentials, storage, then closes Hive', () async {
      final events = <String>[];
      sentrySessionCleanup.onCleanup = () => events.add('sentry');
      when(mockTwakeAppManager.clearOidcUserInfo()).thenAnswer((_) => events.add('oidcUserInfo'));
      when(mockAuthorizationInterceptors.authenticationType).thenAnswer((_) {
        events.add('readAuthType');
        return AuthenticationType.basic;
      });
      when(mockAuthorizationInterceptors.clear()).thenAnswer((_) => events.add('interceptors'));
      when(mockDeleteCredentialInteractor.execute()).thenAnswer((_) async {
        events.add('credentials');
        return Right(UIState.idle);
      });
      when(mockCachingManager.clearAllOrThrow()).thenAnswer((_) async => events.add('hive'));
      when(mockLanguageCacheManager.removeLanguage()).thenAnswer((_) async => events.add('language'));
      when(mockCachingManager.closeHive()).thenAnswer((_) async => events.add('closeHive'));
      addTearDown(() {
        reset(mockAuthorizationInterceptors);
        reset(mockDeleteCredentialInteractor);
        reset(mockCachingManager);
        reset(mockLanguageCacheManager);
      });

      await mockBaseController.clearAllData();

      expect(events.indexOf('oidcUserInfo'), lessThan(events.indexOf('sentry')));
      expect(events.indexOf('sentry'), lessThan(events.indexOf('readAuthType')));
      expect(events.indexOf('readAuthType'), lessThan(events.indexOf('interceptors')));
      expect(events.indexOf('interceptors'), lessThan(events.indexOf('credentials')));
      for (final storage in ['hive', 'language']) {
        expect(events, contains(storage));
        expect(events.indexOf(storage), lessThan(events.indexOf('closeHive')));
      }
      expect(events.last, 'closeHive');
    });

    test('ends the delegation session even when there is no context', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      final activeAccountNotifier = appProviderContainer.read(activeAccountProvider.notifier);
      activeAccountNotifier.applySession(DelegationFixtures.session());
      activeAccountNotifier.select(DelegationFixtures.bobAccountId);
      final attemptBefore = appProviderContainer.read(accountSwitchProvider).currentAttemptId;
      expect(Get.context, isNull);

      await mockBaseController.clearAllData();

      expect(appProviderContainer.read(accountSwitchProvider).currentAttemptId, attemptBefore + 1);
      expect(appProviderContainer.read(activeAccountProvider), isNull);
    });

    test('clears the ecosystem state even when no dashboard is mounted', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      final handler = _CountingEcosystemHandler();
      appProviderContainer.read(linagoraEcosystemHandlerRegistryProvider).register(handler);

      await mockBaseController.clearAllData();

      expect(handler.cleared, 1);
    });

    test('clears WebView cookies and storage, so the next account has no Drive session', () async {
      final webViewPlatform = _RecordingWebViewDataPlatform();
      InAppWebViewPlatform.instance = webViewPlatform;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);

      await mockBaseController.clearAllData();

      expect(webViewPlatform.calls, ['cookies', 'storage']);
    });
  });

  group('BaseController without a session-end registry', () {
    late CapturingLogHandler logHandler;

    setUp(() {
      logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
      Get.delete<SessionEndRegistry>(force: true);
      clearInteractions(mockCachingManager);
      when(mockTwakeAppManager.runClearDataOnce(any)).thenAnswer(
        (invocation) => (invocation.positionalArguments[0] as Future<void> Function())());
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      addTearDown(() {
        AppLoggerRegistry.instance.resetForTesting();
        SessionEndBindings().dependencies();
      });
    });

    List<String> registryWarnings() => logHandler.warningRecords
        .map((record) => record.rawMessage)
        .where((message) => message.contains('SessionEndRegistry is not bound'))
        .toList();

    test('clearAllData clears nothing and logs that the registry is missing', () async {
      await mockBaseController.clearAllData();

      verifyNever(mockCachingManager.clearAllOrThrow());
      expect(registryWarnings(), [contains('teardown')]);
    });

    test('an account switch logs that the registry is missing before it prepares', () async {
      await mockBaseController.logoutToSignInNewAccount(
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
        onSuccessCallback: () {},
        onFailureCallback: ({exception}) {},
      );

      expect(registryWarnings(), contains(contains('prepare')));
    });
  });

  group('CredentialsSessionTeardown', () {
    tearDown(() {
      reset(mockAuthorizationInterceptors);
      reset(mockDeleteCredentialInteractor);
      reset(mockDeleteAuthorityOidcInteractor);
    });

    test('basic: throws the failure when the credentials cannot be deleted', () async {
      final failure = DeleteCredentialFailure(Exception('disk'));
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      when(mockDeleteCredentialInteractor.execute()).thenAnswer((_) async => Left(failure));

      await expectLater(const CredentialsSessionTeardown().onTeardown(), throwsA(same(failure)));
    });

    test('OIDC: throws the failure when the authority cannot be deleted', () async {
      final failure = DeleteAuthorityOidcFailure(Exception('disk'));
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);
      when(mockDeleteAuthorityOidcInteractor.execute()).thenAnswer((_) async => Left(failure));

      await expectLater(const CredentialsSessionTeardown().onTeardown(), throwsA(same(failure)));
    });

    test('completes when the credentials are deleted', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      when(mockDeleteCredentialInteractor.execute())
          .thenAnswer((_) async => Right(DeleteCredentialSuccess()));

      await const CredentialsSessionTeardown().onTeardown();

      verify(mockDeleteCredentialInteractor.execute()).called(1);
    });
  });

  group('MailCacheSessionPrepare', () {
    setUp(() => clearInteractions(mockCachingManager));

    test('clears the mail cache once when the session is present', () async {
      await const MailCacheSessionPrepare().onPrepare(SessionEndContext(
        trigger: SessionEndTrigger.userSignOut,
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
      ));

      verify(mockCachingManager.clearMailDataCached()).called(1);
    });

    test('clears nothing when the session is missing', () async {
      await const MailCacheSessionPrepare().onPrepare(const SessionEndContext(
        trigger: SessionEndTrigger.userSignOut,
      ));

      verifyNever(mockCachingManager.clearMailDataCached());
    });
  });

  group('BaseController::getMinInputLengthAutocomplete::test', () {
    late MockBaseController mockBaseController;

    setUp(() {
      mockBaseController = MockBaseController();
    });

    test('SHOULD return session min input length WHEN AutocompleteCapability available', () {
      // Arrange
      const expectedMinInputLength = 5;
      final session = Session(
        {
          tmailContactCapabilityIdentifier: AutocompleteCapability(
            minInputLength: UnsignedInt(expectedMinInputLength)
          )
        },
        {
          AccountFixtures.aliceAccountId: Account(
            AccountName('Alice'),
            true,
            false,
            {
              tmailContactCapabilityIdentifier: AutocompleteCapability(
                minInputLength: UnsignedInt(expectedMinInputLength)
              )
            },
          )
        },
        {},
        UserName(''),
        Uri(),
        Uri(),
        Uri(),
        Uri(),
        State(''));

      // Act
      final result = mockBaseController.getMinInputLengthAutocomplete(
        session: session,
        accountId: AccountFixtures.aliceAccountId,
      );

      // Assert
      expect(result, expectedMinInputLength);
    });

    test('SHOULD return session min input length WHEN AutocompleteCapability available, but no minInputLength', () {
      // Arrange
      const expectedMinInputLength = AppConfig.defaultMinInputLengthAutocomplete;
      final session = Session(
        {
          tmailContactCapabilityIdentifier: AutocompleteCapability()
        },
        {
          AccountFixtures.aliceAccountId: Account(
            AccountName('Alice'),
            true,
            false,
            {
              tmailContactCapabilityIdentifier: AutocompleteCapability()
            },
          )
        },
        {},
        UserName(''),
        Uri(),
        Uri(),
        Uri(),
        Uri(),
        State(''),
      );

      // Act
      final result = mockBaseController.getMinInputLengthAutocomplete(
        session: session,
        accountId: AccountFixtures.aliceAccountId,
      );

      // Assert
      expect(result, expectedMinInputLength);
    });

    test('SHOULD return default min input length WHEN AutocompleteCapability is not available', () {
      // Arrange
      final session = Session(
        {
          tmailContactCapabilityIdentifier: EmptyCapability()
        },
        {
          AccountFixtures.aliceAccountId: Account(
            AccountName('Alice'),
            true,
            false,
            {
              tmailContactCapabilityIdentifier: EmptyCapability()
            },
          )
        },
        {},
        UserName(''),
        Uri(),
        Uri(),
        Uri(),
        Uri(),
        State(''));

      // Act
      final result = mockBaseController.getMinInputLengthAutocomplete(
        session: session,
        accountId: AccountFixtures.aliceAccountId,
      );

      // Assert
      expect(result, AppConfig.defaultMinInputLengthAutocomplete);
    });
  });
  group('WebComposerSessionPrepare', () {
    late ComposerManager composerManager;

    setUp(() {
      mockBaseController.resetState();
      clearInteractions(mockTwakeAppManager);
      composerManager = ComposerManager();
      composerManager.composers['1'] = const ComposerView(key: Key('1'), composerId: '1');
      composerManager.composerIdsQueue.add('1');
      Get.put<ComposerManager>(composerManager);
      addTearDown(() {
        PlatformInfo.isTestingForWeb = false;
        Get.delete<ComposerManager>(force: true);
        Get.delete<RemoveAllComposerCacheInteractor>(force: true);
      });
    });

    FakeComposerCacheRepository registerCacheRemoval({Object? error}) {
      final repository = FakeComposerCacheRepository(mockBaseController.events, error: error);
      Get.put(RemoveAllComposerCacheInteractor(repository));
      return repository;
    }

    test('web: closes composers, clears hasComposer and removes the account snapshots', () async {
      PlatformInfo.isTestingForWeb = true;
      final repository = registerCacheRemoval();
      final session = SessionFixtures.aliceSession;

      await const WebComposerSessionPrepare().onPrepare(SessionEndContext(
        trigger: SessionEndTrigger.userSignOut,
        session: session,
        accountId: AccountFixtures.aliceAccountId,
      ));

      expect(composerManager.composers, isEmpty);
      expect(composerManager.composerIdsQueue, isEmpty);
      verify(mockTwakeAppManager.setHasComposer(false)).called(1);
      expect(repository.removedFor?.accountId, AccountFixtures.aliceAccountId);
      expect(repository.removedFor?.userName, session.username);
    });

    test('mobile: leaves composers and cache untouched', () async {
      final repository = registerCacheRemoval();

      await const WebComposerSessionPrepare().onPrepare(SessionEndContext(
        trigger: SessionEndTrigger.userSignOut,
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
      ));

      expect(composerManager.composers.keys, ['1']);
      verifyNever(mockTwakeAppManager.setHasComposer(any));
      expect(repository.removedFor, isNull);
    });

    test('web without the cache interactor: still closes composers without throwing', () async {
      PlatformInfo.isTestingForWeb = true;

      await const WebComposerSessionPrepare().onPrepare(SessionEndContext(
        trigger: SessionEndTrigger.userSignOut,
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
      ));

      expect(composerManager.composers, isEmpty);
    });

    test('web: a storage failure does not break logout', () async {
      PlatformInfo.isTestingForWeb = true;
      registerCacheRemoval(error: Exception('storage disabled'));

      await expectLater(
        const WebComposerSessionPrepare().onPrepare(SessionEndContext(
          trigger: SessionEndTrigger.userSignOut,
          session: SessionFixtures.aliceSession,
          accountId: AccountFixtures.aliceAccountId,
        )),
        completes,
      );
      expect(composerManager.composers, isEmpty);
    });

    for (final (name, exception) in [
      ('401', const BadCredentialsException()),
      ('refresh token failure', RefreshTokenFailedException()),
    ]) {
      test('web $name with a composer open: keeps composers and snapshots for re-login', () async {
        PlatformInfo.isTestingForWeb = true;
        when(mockTwakeAppManager.hasComposer).thenReturn(true);
        final repository = registerCacheRemoval();

        mockBaseController.handleUrgentException(exception: exception);
        await pumpEventQueue();

        expect(mockBaseController.logoutCalls, 1);
        expect(composerManager.composers.keys, ['1']);
        expect(repository.removedFor, isNull);
        verifyNever(mockTwakeAppManager.setHasComposer(false));
      });
    }

    testWidgets('web logout removes the snapshots before clearing data', (tester) async {
      PlatformInfo.isTestingForWeb = true;
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      registerCacheRemoval();
      await tester.pumpWidget(const SizedBox());

      mockBaseController.logout(
        tester.element(find.byType(SizedBox)),
        SessionFixtures.aliceSession,
        AccountFixtures.aliceAccountId,
        'alice@example.com',
      );
      await tester.pumpAndSettle();

      expect(mockBaseController.events, ['removeAllComposerCache', 'logout']);
    });

    testWidgets('web basic logout revokes the other tabs, OIDC does not', (tester) async {
      PlatformInfo.isTestingForWeb = true;
      registerCacheRemoval();
      await tester.pumpWidget(const SizedBox());
      for (final (type, calls) in [
        (AuthenticationType.basic, 1),
        (AuthenticationType.oidc, 0),
      ]) {
        clearInteractions(mockCachingManager);
        when(mockAuthorizationInterceptors.authenticationType).thenReturn(type);
        when(mockLogoutOidcInteractor.execute()).thenAnswer((_) => const Stream.empty());

        mockBaseController.logout(
          tester.element(find.byType(SizedBox)),
          SessionFixtures.aliceSession,
          AccountFixtures.aliceAccountId,
          'alice@example.com',
        );
        await tester.pumpAndSettle();

        calls == 0
            ? verifyNever(mockCachingManager.revokeOtherTabs())
            : verify(mockCachingManager.revokeOtherTabs()).called(calls);
      }
    });
  });

  group('BaseController::logoutToSignInNewAccount', () {
    setUp(() {
      mockBaseController.resetState();
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      when(mockTwakeAppManager.runClearDataOnce(any)).thenAnswer((_) async {
        mockBaseController.events.add('clearAllData');
      });
    });

    test('removes delegated composer snapshots before clearing data', () async {
      final store = _SnapshotStore(mockBaseController.events);
      Get.put<EndedDelegationStore>(store);
      addTearDown(() => Get.delete<EndedDelegationStore>(force: true));
      final session = DelegationFixtures.session();

      await mockBaseController.logoutToSignInNewAccount(
        session: session,
        accountId: DelegationFixtures.aliceAccountId,
        onSuccessCallback: () {},
        onFailureCallback: ({Object? exception}) => fail('$exception'),
      );

      expect(mockBaseController.events, ['snapshots', 'clearAllData']);
      expect(store.personalAccountId, DelegationFixtures.aliceAccountId);
      expect(store.userName, session.username);
    });
  });

  group('BaseController::showBlockedLinkToast', () {
    setUp(() => clearInteractions(mockAppToast));

    testWidgets('SHOULD show the link cannot be opened error toast', (tester) async {
      await tester.pumpWidget(const GetMaterialApp(
        localizationsDelegates: [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: LocalizationService.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(),
      ));
      await tester.pump();

      mockBaseController.showBlockedLinkToast();

      verify(mockAppToast.showToastErrorMessage(any, "This link can't be opened")).called(1);
    });
  });

  group('BaseController::logoutToSignInNewAccount', () {
    late _TestSentrySessionCleanup sentrySessionCleanup;

    setUp(() {
      sentrySessionCleanup = _TestSentrySessionCleanup();
      Get.put<SentrySessionCleanup>(sentrySessionCleanup);
      addTearDown(() => Get.delete<SentrySessionCleanup>());
      clearInteractions(mockCachingManager);
      when(mockTwakeAppManager.runClearDataOnce(any)).thenAnswer(
        (invocation) => (invocation.positionalArguments[0] as Future<void> Function())());
    });

    Future<void> logout({
      required FutureOr<void> Function() onSuccess,
      required FutureOr<void> Function({Object? exception}) onFailure,
    }) => mockBaseController.logoutToSignInNewAccount(
      session: SessionFixtures.aliceSession,
      accountId: AccountFixtures.aliceAccountId,
      onSuccessCallback: onSuccess,
      onFailureCallback: onFailure,
    );

    test('web basic session: revokes the other tabs, OIDC does not', () async {
      PlatformInfo.isTestingForWeb = true;
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
      when(mockLogoutOidcInteractor.execute()).thenAnswer(
        (_) => Stream.value(Right<Failure, Success>(LogoutOidcSuccess())));
      for (final (type, calls) in [
        (AuthenticationType.basic, 1),
        (AuthenticationType.oidc, 0),
      ]) {
        clearInteractions(mockCachingManager);
        when(mockAuthorizationInterceptors.authenticationType).thenReturn(type);

        await logout(onSuccess: () {}, onFailure: ({exception}) => fail('$exception'));

        calls == 0
            ? verifyNever(mockCachingManager.revokeOtherTabs())
            : verify(mockCachingManager.revokeOtherTabs()).called(calls);
      }
    });

    test('basic session: completes only after the success callback completed', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      final signIn = Completer<void>();
      var failures = 0;
      var isDone = false;

      final logoutFuture = logout(
        onSuccess: () => signIn.future,
        onFailure: ({exception}) => failures++,
      ).then((_) => isDone = true);
      await pumpEventQueue();

      verify(mockCachingManager.clearAllOrThrow()).called(1);
      expect(isDone, isFalse);

      signIn.complete();
      await logoutFuture;

      expect(isDone, isTrue);
      expect(failures, 0);
    });

    test('OIDC session: completes only after the success callback completed', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);
      when(mockLogoutOidcInteractor.execute()).thenAnswer(
        (_) => Stream.value(Right<Failure, Success>(LogoutOidcSuccess())));
      final signIn = Completer<void>();
      var isDone = false;

      final logoutFuture = logout(
        onSuccess: () => signIn.future,
        onFailure: ({exception}) => fail('the logout succeeded'),
      ).then((_) => isDone = true);
      await pumpEventQueue();

      verify(mockCachingManager.clearAllOrThrow()).called(1);
      expect(isDone, isFalse);

      signIn.complete();
      await logoutFuture;
      expect(isDone, isTrue);
    });

    test('OIDC logout cancelled by the user: clears data and completes after '
        'the failure callback completed', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);
      when(mockLogoutOidcInteractor.execute()).thenAnswer((_) => Stream.value(
        Left<Failure, Success>(LogoutOidcFailure(
          PlatformException(code: OIDCConstant.endSessionFailedCode)))));
      final signIn = Completer<void>();
      Object? reported;
      var isDone = false;

      final logoutFuture = logout(
        onSuccess: () => fail('the logout was cancelled'),
        onFailure: ({exception}) {
          reported = exception;
          return signIn.future;
        },
      ).then((_) => isDone = true);
      await pumpEventQueue();

      verify(mockCachingManager.clearAllOrThrow()).called(1);
      expect(reported, isA<UserCancelledLogoutOIDCFlowException>());
      expect(isDone, isFalse);

      signIn.complete();
      await logoutFuture;
      expect(isDone, isTrue);
    });

    test('OIDC logout failure: keeps the data and reports no exception', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);
      when(mockLogoutOidcInteractor.execute()).thenAnswer((_) => Stream.value(
        Left<Failure, Success>(LogoutOidcFailure(Exception('server down')))));
      var failures = 0;
      Object? reported;

      await logout(
        onSuccess: () => fail('the logout failed'),
        onFailure: ({exception}) {
          failures++;
          reported = exception;
        },
      );

      verifyNever(mockCachingManager.clearAllOrThrow());
      expect(failures, 1);
      expect(reported, isNull);
    });

    test('OIDC logout failure: completes only after the failure callback completed', () async {
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.oidc);
      when(mockLogoutOidcInteractor.execute()).thenAnswer((_) => Stream.value(
        Left<Failure, Success>(LogoutOidcFailure(Exception('server down')))));
      final recovery = Completer<void>();
      var isDone = false;

      final logoutFuture = logout(
        onSuccess: () => fail('the logout failed'),
        onFailure: ({exception}) => recovery.future,
      ).then((_) => isDone = true);
      await pumpEventQueue();
      expect(isDone, isFalse);

      recovery.complete();
      await logoutFuture;
      expect(isDone, isTrue);
    });
  });

  group('BaseController::logout with a kept sign-in email link', () {
    late SessionStorageManager sessionStorage;

    setUp(() {
      mockBaseController.resetState();
      PlatformInfo.isTestingForWeb = true;
      when(mockAuthorizationInterceptors.authenticationType).thenReturn(AuthenticationType.basic);
      sessionStorage = Get.put(SessionStorageManager());
      addTearDown(() {
        sessionStorage.remove(SignInEmailLink.storageKey);
        PlatformInfo.isTestingForWeb = false;
        Get.delete<SessionStorageManager>(force: true);
      });
    });

    // A forced logout keeps the page so the same user lands back on it; a user sign out ends that
    // intent, or the next user signing in on this tab is sent to the previous user's delegated mailbox.
    testWidgets('a user sign out SHOULD drop the link kept by an earlier forced logout', (tester) async {
      keepSignInEmailLink('/dashboard', {'account': 'alice-delegated-account'});
      expect(isSignInEmailLinkKept(), isTrue);
      await tester.pumpWidget(const SizedBox());

      mockBaseController.logout(tester.element(find.byType(SizedBox)), null, null, 'bob@example.com');
      await tester.pumpAndSettle();

      expect(mockBaseController.logoutCalls, 1);
      expect(isSignInEmailLinkKept(), isFalse, reason: 'the next user to sign in on this tab takes it');
    });
  });
}

class _RecordingWebViewDataPlatform extends InAppWebViewPlatform {
  final calls = <String>[];

  @override
  PlatformCookieManager createPlatformCookieManager(PlatformCookieManagerCreationParams params) =>
      _RecordingCookieManager(params, calls);

  @override
  PlatformWebStorageManager createPlatformWebStorageManager(PlatformWebStorageManagerCreationParams params) =>
      _RecordingWebStorageManager(params, calls);
}

class _RecordingCookieManager extends PlatformCookieManager {
  _RecordingCookieManager(super.params, this.calls) : super.implementation();

  final List<String> calls;

  @override
  Future<bool> deleteAllCookies() async {
    calls.add('cookies');
    return true;
  }
}

class _RecordingWebStorageManager extends PlatformWebStorageManager {
  _RecordingWebStorageManager(super.params, this.calls) : super.implementation();

  final List<String> calls;

  @override
  Future<void> deleteAllData() async => calls.add('storage');
}
