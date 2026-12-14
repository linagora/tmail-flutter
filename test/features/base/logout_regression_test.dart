import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
// The platform interface is reached through `workplace`, which owns the dependency.
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/account/authentication_type.dart';
import 'package:model/oidc/response/oidc_user_info.dart';
import 'package:tmail_ui_user/features/base/base_controller.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/base/sentry_session_cleanup.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/utils/session_storage_manager.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view_web.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/ended_delegation_cleanup.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/ended_delegation_store.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/sign_in_email_link.dart';
import 'package:tmail_ui_user/features/login/data/local/token_oidc_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/exceptions/authentication_exception.dart';
import 'package:tmail_ui_user/features/login/domain/state/delete_authority_oidc_state.dart';
import 'package:tmail_ui_user/features/login/domain/state/delete_credential_state.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/repository/composer_cache_repository.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/drive_attachment_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/linagora_ecosystem_handler_registry.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/workplace_fqdn_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_attachment_enabled_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_ecosystem_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_user_info_notifier.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../fixtures/active_account_source_fixtures.dart';
import '../../fixtures/delegation_fixtures.dart';
import '../../fixtures/sign_in_email_link_fixtures.dart';
import '../login/data/local/memory_token_oidc_cache_client.dart';
import 'logout_regression_harness.dart';
import 'logout_regression_test.mocks.dart';

/// Pins what a logout did before the session-end registry: run it on the
/// commit before the refactor and on the refactor itself. Only
/// `logout_regression_harness.dart` differs between the two; every test body
/// here is the same.
@GenerateNiceMocks([
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<ToastManager>(),
  MockSpec<BeforeReconnectManager>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cachingManager = MockCachingManager();
  final languageCacheManager = MockLanguageCacheManager();
  final interceptors = MockAuthorizationInterceptors();
  final deleteCredential = MockDeleteCredentialInteractor();
  final deleteAuthorityOidc = MockDeleteAuthorityOidcInteractor();
  late TwakeAppManager twakeAppManager;
  late List<String> events;

  final session = DelegationFixtures.session();
  final accountId = DelegationFixtures.aliceAccountId;

  setUpAll(() {
    Get.testMode = true;
    Get.put<CachingManager>(cachingManager);
    Get.put<LanguageCacheManager>(languageCacheManager);
    Get.put<AuthorizationInterceptors>(interceptors);
    Get.put<AuthorizationInterceptors>(interceptors, tag: BindingTag.isolateTag);
    Get.put<DynamicUrlInterceptors>(MockDynamicUrlInterceptors());
    Get.put<DeleteCredentialInteractor>(deleteCredential);
    Get.put<DeleteAuthorityOidcInteractor>(deleteAuthorityOidc);
    Get.put<LogoutOidcInteractor>(MockLogoutOidcInteractor());
    Get.put<AppToast>(MockAppToast());
    Get.put<ImagePaths>(MockImagePaths());
    Get.put<ResponsiveUtils>(MockResponsiveUtils());
    Get.put<Uuid>(MockUuid());
    Get.put<ToastManager>(MockToastManager());
    Get.put<BeforeReconnectManager>(MockBeforeReconnectManager());
    // The dashboard registers these once for the app lifetime.
    final ecosystem = appProviderContainer.read(linagoraEcosystemHandlerRegistryProvider);
    if (!ecosystem.hasHandlers) {
      ecosystem
        ..register(DriveAttachmentEcosystemHandler())
        ..register(WorkplaceFqdnEcosystemHandler(
          ref: ecosystem.ref,
          resolveOwnerEmail: () => null,
        ));
    }
  });

  tearDownAll(Get.reset);

  setUp(() {
    events = [];
    twakeAppManager = TwakeAppManager();
    Get.put<TwakeAppManager>(twakeAppManager);
    Get.put<SentrySessionCleanup>(_RecordingSentryCleanup(events));
    Get.put<EndedDelegationStore>(_RecordingSnapshotStore(events));
    Get.put(SessionStorageManager());
    bindSessionEnd();

    // The WebView managers are singletons: they keep the first platform, so it
    // records into whichever test runs.
    InAppWebViewPlatform.instance = _RecordingWebViewDataPlatform(() => events);

    for (final mock in [cachingManager, languageCacheManager, interceptors, deleteCredential, deleteAuthorityOidc]) {
      reset(mock);
    }
    when(interceptors.authenticationType).thenReturn(AuthenticationType.basic);
    when(interceptors.clear()).thenAnswer((_) => events.add('clearInterceptors'));
    when(cachingManager.revokeOtherTabs()).thenAnswer((_) => events.add('revokeOtherTabs'));
    when(cachingManager.clearMailDataCached()).thenAnswer((_) async => events.add('clearMailDataCached'));
    stubCacheClear(cachingManager, () async => events.add('clearCache'));
    when(cachingManager.closeHive()).thenAnswer((_) async => events.add('closeHive'));
    when(languageCacheManager.removeLanguage()).thenAnswer((_) async => events.add('removeLanguage'));
    when(deleteCredential.execute()).thenAnswer((_) async {
      events.add('deleteCredential');
      return Right<Failure, Success>(DeleteCredentialSuccess());
    });
    when(deleteAuthorityOidc.execute()).thenAnswer((_) async {
      events.add('deleteAuthorityOidc');
      return Right<Failure, Success>(DeleteAuthorityOidcSuccess());
    });
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    debugDefaultTargetPlatformOverride = null;
    unbindSessionEnd();
    Get.find<SessionStorageManager>().remove(SignInEmailLink.storageKey);
    Get.delete<SessionStorageManager>(force: true);
    Get.delete<EndedDelegationStore>(force: true);
    Get.delete<SentrySessionCleanup>(force: true);
    Get.delete<TwakeAppManager>(force: true);
    Get.delete<ComposerManager>(force: true);
    Get.delete<RemoveAllComposerCacheInteractor>(force: true);
  });

  ComposerManager openComposer() {
    final composerManager = ComposerManager();
    composerManager.composers['1'] = const ComposerView(key: Key('1'), composerId: '1');
    composerManager.composerIdsQueue.add('1');
    Get.put<ComposerManager>(composerManager);
    Get.put(RemoveAllComposerCacheInteractor(_RecordingComposerCacheRepository(events)));
    return composerManager;
  }

  int indexOf(String event) {
    final index = events.indexOf(event);
    expect(index, isNot(-1), reason: '$event never ran: $events');
    return index;
  }

  group('A user sign out prepares the session end in the old order', () {
    testWidgets('web basic: other tabs, sign-in link, composers, snapshots, mail cache, then sign out',
        (tester) async {
      PlatformInfo.isTestingForWeb = true;
      keepSignInEmailLink('/dashboard', {'account': 'bob'});
      final composerManager = openComposer();
      final controller = _LogoutController(events);
      await tester.pumpWidget(const SizedBox());

      controller.logout(tester.element(find.byType(SizedBox)), session, accountId, 'alice@example.com');
      await tester.runAsync(() => controller.routedToLogin.future);

      const prepare = ['revokeOtherTabs', 'removeAllComposerCache', 'snapshots', 'clearMailDataCached'];
      expect(events.where(prepare.contains).toList(), prepare);
      expect(indexOf('clearMailDataCached'), lessThan(indexOf('clearInterceptors')));
      expect(composerManager.composers, isEmpty);
      expect(isSignInEmailLinkKept(), isFalse);
    });

    test('an account switch revokes other tabs and drops snapshots, but keeps mail cache, composers '
        'and the sign-in link', () async {
      PlatformInfo.isTestingForWeb = true;
      keepSignInEmailLink('/dashboard', {'account': 'bob'});
      final composerManager = openComposer();
      final controller = _LogoutController(events);

      await controller.logoutToSignInNewAccount(
        session: session,
        accountId: accountId,
        onSuccessCallback: () {},
        onFailureCallback: ({Object? exception}) => fail('$exception'),
      );

      expect(events, containsAll(['revokeOtherTabs', 'snapshots']));
      expect(events, isNot(contains('clearMailDataCached')));
      expect(events, isNot(contains('removeAllComposerCache')));
      expect(composerManager.composers, isNotEmpty);
      expect(isSignInEmailLinkKept(), isTrue);
    });

    test('a forced logout prepares nothing: mail cache, composers and sign-in link stay', () async {
      PlatformInfo.isTestingForWeb = true;
      keepSignInEmailLink('/dashboard', {'account': 'bob'});
      final composerManager = openComposer();
      final controller = _LogoutController(events);

      await controller.clearDataAndGoToLoginPage();

      for (final step in ['revokeOtherTabs', 'removeAllComposerCache', 'snapshots', 'clearMailDataCached']) {
        expect(events, isNot(contains(step)));
      }
      expect(composerManager.composers, isNotEmpty);
      expect(isSignInEmailLinkKept(), isTrue);
      expect(events.last, 'routeToLogin');
    });
  });

  group('The session end clears in the old order', () {
    test('user info and Workplace go before Sentry, Sentry before the credentials, '
        'interceptors before stored credentials and caches, Hive closes last', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      twakeAppManager.setOidcUserInfo(const OidcUserInfo(sub: 'alice'));
      appProviderContainer.read(workplaceFqdnUserInfoProvider.notifier).setFqdn('workplace.example.com');
      when(deleteCredential.execute()).thenAnswer((_) async {
        events.add('deleteCredential');
        if (twakeAppManager.oidcUserInfo == null &&
            appProviderContainer.read(workplaceFqdnUserInfoProvider) == null) {
          events.add('userInfoGoneBeforeCredentials');
        }
        return Right<Failure, Success>(DeleteCredentialSuccess());
      });

      await clearAllDataFor(_LogoutController(events));

      expect(events, contains('userInfoGoneBeforeCredentials'));
      expect(indexOf('sentry'), lessThan(indexOf('deleteCredential')));
      expect(indexOf('clearInterceptors'), lessThan(indexOf('deleteCredential')));
      expect(indexOf('clearInterceptors'), lessThan(indexOf('clearCache')));
      for (final step in ['clearCache', 'removeLanguage', 'deleteCredential', 'webViewCookies', 'webViewStorage']) {
        expect(indexOf(step), lessThan(indexOf('closeHive')), reason: '$step after closeHive: $events');
      }
    });

    test('a stored-credential delete that never ends does not hold back the cache clear', () async {
      final hold = Completer<void>();
      when(deleteCredential.execute()).thenAnswer((_) async {
        events.add('deleteCredential');
        await hold.future;
        return Right<Failure, Success>(DeleteCredentialSuccess());
      });

      final clearing = clearAllDataFor(_LogoutController(events));
      await pumpEventQueue();
      final cacheClearStarted = events.contains('clearCache');
      final languageRemoved = events.contains('removeLanguage');
      hold.complete();
      await clearing;

      expect(cacheClearStarted, isTrue, reason: 'cache clear waited for the credential delete: $events');
      expect(languageRemoved, isTrue, reason: 'language removal waited for the credential delete: $events');
    });

    test('a failing stored-credential delete still clears cache, language and WebView', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      when(deleteCredential.execute()).thenAnswer((_) async {
        events.add('deleteCredential');
        throw Exception('keychain locked');
      });

      await clearAllDataFor(_LogoutController(events));

      expect(events, containsAll(['clearCache', 'removeLanguage', 'webViewCookies', 'webViewStorage']));
    });
  });

  group('The session end still clears everything the old logout cleared', () {
    for (final (type, deletion, other) in [
      (AuthenticationType.basic, 'deleteCredential', 'deleteAuthorityOidc'),
      (AuthenticationType.oidc, 'deleteAuthorityOidc', 'deleteCredential'),
    ]) {
      test('${type.name} session', () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        when(interceptors.authenticationType).thenReturn(type);
        twakeAppManager.setOidcUserInfo(const OidcUserInfo(sub: 'alice'));
        appProviderContainer.read(workplaceFqdnUserInfoProvider.notifier).setFqdn('workplace.example.com');
        appProviderContainer.read(workplaceFqdnEcosystemProvider.notifier).setFqdn('ecosystem.example.com');
        appProviderContainer.read(driveAttachmentEnabledProvider.notifier).setEnabled(false);
        final shown = ActiveAccountSourceFixtures.put(session, shownAccountId: DelegationFixtures.bobAccountId);
        addTearDown(ActiveAccountSourceFixtures.unregister);

        await clearAllDataFor(_LogoutController(events));

        expect(events.where((e) => e == 'clearInterceptors'), hasLength(2), reason: 'both interceptors');
        expect(events, contains(deletion));
        expect(events, isNot(contains(other)));
        expect(events, containsAll([
          'sentry', 'clearCache', 'removeLanguage', 'webViewCookies', 'webViewStorage', 'closeHive',
        ]));
        expect(twakeAppManager.oidcUserInfo, isNull);
        expect(appProviderContainer.read(workplaceFqdnUserInfoProvider), isNull);
        expect(appProviderContainer.read(workplaceFqdnEcosystemProvider), isNull);
        expect(appProviderContainer.read(driveAttachmentEnabledProvider), isTrue);
        expect(shown.activeAccount, isNull);
      });
    }
  });

  group('The delegation session ends in the provider container the app mounts', () {
    testWidgets('the shown account and the account switch end in that container', (tester) async {
      BuildContext? appContext;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: appProviderContainer,
        child: MaterialApp(home: Builder(builder: (context) {
          appContext = context;
          return const SizedBox.shrink();
        })),
      ));
      final activeAccount = appProviderContainer.read(activeAccountProvider.notifier);
      activeAccount.applySession(session);
      activeAccount.select(DelegationFixtures.bobAccountId);
      final attemptBefore = appProviderContainer.read(accountSwitchProvider).currentAttemptId;

      await tester.runAsync(() => clearAllDataFor(_LogoutController(events), context: appContext));

      expect(appProviderContainer.read(activeAccountProvider), isNull);
      expect(appProviderContainer.read(accountSwitchProvider).currentAttemptId, greaterThan(attemptBefore));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Web: a cache that cannot be cleared does not block the sign out', () {
    testWidgets('the user still lands on login with credentials and language removed', (tester) async {
      PlatformInfo.isTestingForWeb = true;
      stubCacheClear(cachingManager, () async {
        events.add('clearCache');
        throw Exception('IndexedDB clear failed');
      });
      final controller = _LogoutController(events);
      await tester.pumpWidget(const SizedBox());

      controller.logout(tester.element(find.byType(SizedBox)), session, accountId, 'alice@example.com');
      await tester.runAsync(() => controller.routedToLogin.future);

      expect(events, containsAll(['deleteCredential', 'removeLanguage', 'routeToLogin']));
    });
  });

  group('A corrupted token box that cannot be cleared', () {
    for (final (platform, web) in [('mobile', false), ('web', true)]) {
      test('$platform: is deleted from disk', () async {
        PlatformInfo.isTestingForWeb = web;
        final client = _UnclearableTokenBox();

        await expectLater(
          TokenOidcCacheManager(client).getTokenOidc('hash'),
          throwsA(isA<NotFoundStoredTokenException>()),
        );

        expect(client.deleteBoxCalls, 1);
      });
    }
  });
}

class _LogoutController extends BaseController {
  _LogoutController(this.events);

  final List<String> events;
  final Completer<void> routedToLogin = Completer<void>();

  @override
  void removeAllPageAndGoToLogin() {
    events.add('routeToLogin');
    if (!routedToLogin.isCompleted) routedToLogin.complete();
  }
}

class _RecordingSentryCleanup implements SentrySessionCleanup {
  _RecordingSentryCleanup(this.events);

  final List<String> events;

  @override
  Future<void> clearForSessionEnd() async => events.add('sentry');
}

class _RecordingComposerCacheRepository extends Fake implements ComposerCacheRepository {
  _RecordingComposerCacheRepository(this.events);

  final List<String> events;

  @override
  Future<void> removeAllComposerCache(AccountId accountId, UserName userName) async =>
      events.add('removeAllComposerCache');
}

class _RecordingSnapshotStore extends Fake implements EndedDelegationStore {
  _RecordingSnapshotStore(this.events);

  final List<String> events;

  @override
  Future<void> removeDelegatedComposerSnapshots({
    required UserName userName,
    required AccountId personalAccountId,
  }) async => events.add('snapshots');

  @override
  Future<Set<AccountId>> storedAccountIds({
    required UserName userName,
    required AccountId personalAccountId,
  }) async => {};

  @override
  Future<StoredDelegatedAccount> describe(UserName userName, AccountId accountId) =>
      throw UnimplementedError();
}

/// A token box whose reads fail as a torn write does and whose clear fails too.
class _UnclearableTokenBox extends MemoryTokenOidcCacheClient {
  int deleteBoxCalls = 0;

  @override
  Future<Never> getItem(String key, {bool isolated = true}) async =>
      throw ArgumentError.value(1949, 'length', 'Not in inclusive range 0..1948');

  @override
  Future<void> clearAllData({bool isolated = true}) async => throw Exception('box locked');

  @override
  Future<void> deleteBox({bool isolated = true}) async => deleteBoxCalls++;
}

class _RecordingWebViewDataPlatform extends InAppWebViewPlatform {
  _RecordingWebViewDataPlatform(this.events);

  final List<String> Function() events;

  @override
  PlatformCookieManager createPlatformCookieManager(PlatformCookieManagerCreationParams params) =>
      _RecordingCookieManager(params, events);

  @override
  PlatformWebStorageManager createPlatformWebStorageManager(PlatformWebStorageManagerCreationParams params) =>
      _RecordingWebStorageManager(params, events);
}

class _RecordingCookieManager extends PlatformCookieManager {
  _RecordingCookieManager(super.params, this.events) : super.implementation();

  final List<String> Function() events;

  @override
  Future<bool> deleteAllCookies() async {
    events().add('webViewCookies');
    return true;
  }
}

class _RecordingWebStorageManager extends PlatformWebStorageManager {
  _RecordingWebStorageManager(super.params, this.events) : super.implementation();

  final List<String> Function() events;

  @override
  Future<void> deleteAllData() async => events().add('webViewStorage');
}
