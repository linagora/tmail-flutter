import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/sentry/sentry_manager.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:mockito/mockito.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_local_settings_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option_registry.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/preferences_controller.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/get_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/update_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/domain/usecases/get_server_setting_interactor.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/notifier/server_settings_cache_notifier.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';

import '../../../../fixtures/session_fixtures.dart';

class _MockCachingManager extends Mock implements CachingManager {}
class _MockLanguageCacheManager extends Mock implements LanguageCacheManager {}
class _MockAuthorizationInterceptors extends Mock implements AuthorizationInterceptors {}
class _MockDynamicUrlInterceptors extends Mock implements DynamicUrlInterceptors {}
class _MockDeleteCredentialInteractor extends Mock implements DeleteCredentialInteractor {}
class _MockLogoutOidcInteractor extends Mock implements LogoutOidcInteractor {}
class _MockDeleteAuthorityOidcInteractor extends Mock implements DeleteAuthorityOidcInteractor {}
class _MockAppToast extends Mock implements AppToast {}
class _MockImagePaths extends Mock implements ImagePaths {}
class _MockResponsiveUtils extends Mock implements ResponsiveUtils {}
class _MockUuid extends Mock implements Uuid {}
class _MockToastManager extends Mock implements ToastManager {}
class _MockTwakeAppManager extends Mock implements TwakeAppManager {}
class _MockGetSessionInteractor extends Mock implements GetSessionInteractor {}
class _MockGetAuthenticatedAccountInteractor extends Mock implements GetAuthenticatedAccountInteractor {}
class _MockUpdateAccountCacheInteractor extends Mock implements UpdateAccountCacheInteractor {}
class _MockGetOidcUserInfoInteractor extends Mock implements GetOidcUserInfoInteractor {}
class _MockManageAccountDashBoardController extends Mock implements ManageAccountDashBoardController {
  @override
  final accountId = Rxn<AccountId>();

  Session? session;

  @override
  Session? get sessionCurrent => session;

  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}
class _MockGetServerSettingInteractor extends Mock implements GetServerSettingInteractor {}
class _MockGetLocalSettingsInteractor extends Mock implements GetLocalSettingsInteractor {}
class _PendingGetServerSettingInteractor extends Fake implements GetServerSettingInteractor {
  @override
  Stream<Either<Failure, Success>> execute(AccountId accountId) => Stream.value(Right(GettingServerSetting()));
}
class _SilentGetLocalSettingsInteractor extends Fake implements GetLocalSettingsInteractor {
  @override
  Stream<Either<Failure, Success>> execute() => const Stream.empty();
}
class _FakeGetCachedMailboxesInteractor extends Fake implements GetCachedMailboxesInteractor {
  _FakeGetCachedMailboxesInteractor(this.result);

  final Either<Failure, Success> result;
  final calls = <AccountId>[];

  @override
  Stream<Either<Failure, Success>> execute(Session session, AccountId accountId) {
    calls.add(accountId);
    return Stream.fromIterable([Right(GetAllMailboxLoading()), result]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sentryManager = SentryManager.instance;
  late PreferencesController controller;
  late ProviderContainer container;
  late ServerSettingsCache serverSettingsCache;
  late _MockManageAccountDashBoardController dashboardController;
  final myAccountId = AccountId(Id('my-account-id'));

  setUp(() {
    Get.testMode = true;
    Get.put<CachingManager>(_MockCachingManager());
    Get.put<LanguageCacheManager>(_MockLanguageCacheManager());
    Get.put<AuthorizationInterceptors>(_MockAuthorizationInterceptors());
    Get.put<AuthorizationInterceptors>(
      _MockAuthorizationInterceptors(),
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(_MockDynamicUrlInterceptors());
    Get.put<DeleteCredentialInteractor>(_MockDeleteCredentialInteractor());
    Get.put<LogoutOidcInteractor>(_MockLogoutOidcInteractor());
    Get.put<DeleteAuthorityOidcInteractor>(_MockDeleteAuthorityOidcInteractor());
    Get.put<AppToast>(_MockAppToast());
    Get.put<ImagePaths>(_MockImagePaths());
    Get.put<ResponsiveUtils>(_MockResponsiveUtils());
    Get.put<Uuid>(_MockUuid());
    Get.put<ToastManager>(_MockToastManager());
    Get.put<TwakeAppManager>(_MockTwakeAppManager());
    Get.put<GetSessionInteractor>(_MockGetSessionInteractor());
    Get.put<GetAuthenticatedAccountInteractor>(_MockGetAuthenticatedAccountInteractor());
    Get.put<UpdateAccountCacheInteractor>(_MockUpdateAccountCacheInteractor());
    Get.put<GetOidcUserInfoInteractor>(_MockGetOidcUserInfoInteractor());
    dashboardController = _MockManageAccountDashBoardController();
    Get.put<ManageAccountDashBoardController>(dashboardController);

    container = ProviderContainer();
    serverSettingsCache = RiverpodServerSettingsCache(container);
    controller = PreferencesController(
      _MockGetServerSettingInteractor(),
      _MockGetLocalSettingsInteractor(),
      PreferenceOptionRegistry([]),
      serverSettingsCache: serverSettingsCache,
    );
    sentryManager
      ..setSentryReportingDefault(false)
      ..setSentryReportingConsent(false);
  });

  tearDown(() {
    sentryManager
      ..setSentryReportingConsent(null)
      ..setSentryReportingDefault(true);
    Get.deleteAll();
    container.dispose();
  });

  test('applies consent returned by a successful server settings fetch', () {
    controller.onData(Right(GetServerSettingSuccess(
      TMailServerSettingOptions(sentryUserOptIn: true),
    )));

    expect(sentryManager.isSentryReportingAllowed, isTrue);
    expect(controller.settingOption.value?.sentryUserOptIn, isTrue);
  });

  test('applies an update only after the server acknowledges it', () {
    controller.onData(Right(UpdatingServerSetting()));

    expect(sentryManager.isSentryReportingAllowed, isFalse);

    controller.onData(Right(UpdateServerSettingSuccess(
      TMailServerSettingOptions(sentryUserOptIn: true),
    )));

    expect(sentryManager.isSentryReportingAllowed, isTrue);
  });

  test('fetch and update failures preserve the consent already in effect', () {
    sentryManager.setSentryReportingConsent(true);

    controller.onData(Left(GetServerSettingFailure(StateError('fetch failed'))));
    expect(sentryManager.isSentryReportingAllowed, isTrue);

    controller.onData(Left(UpdateServerSettingFailure(StateError('update failed'))));
    expect(sentryManager.isSentryReportingAllowed, isTrue);
  });

  group('server settings cache', () {
    test('stores the options a successful fetch returns for my account', () {
      dashboardController.accountId.value = myAccountId;
      final options = TMailServerSettingOptions(alwaysReadReceipts: true);

      controller.onData(Right(GetServerSettingSuccess(options)));

      expect(serverSettingsCache.freshOptionsOf(myAccountId), options);
    });

    test('stores the options the server acknowledged after an update', () {
      dashboardController.accountId.value = myAccountId;
      serverSettingsCache.store(
        myAccountId,
        TMailServerSettingOptions(alwaysReadReceipts: false),
      );
      final updated = TMailServerSettingOptions(alwaysReadReceipts: true);

      controller.onData(Right(UpdateServerSettingSuccess(updated)));

      expect(serverSettingsCache.freshOptionsOf(myAccountId), updated);
    });

    test('should not replace the cached options when the fetch fails', () {
      dashboardController.accountId.value = myAccountId;
      final cached = TMailServerSettingOptions(alwaysReadReceipts: true);
      serverSettingsCache.store(myAccountId, cached);

      controller.onData(Left(GetServerSettingFailure(StateError('fetch failed'))));

      expect(serverSettingsCache.freshOptionsOf(myAccountId), cached);
    });

    test('should not store anything when no account is known', () {
      controller.onData(Right(GetServerSettingSuccess(
        TMailServerSettingOptions(alwaysReadReceipts: true),
      )));

      expect(container.read(serverSettingsCacheProvider), isNull);
    });
  });

  group('team mailbox detection', () {
    final inbox = PresentationMailbox(MailboxId(Id('inbox')), role: PresentationMailbox.roleInbox);
    final teamRoot = PresentationMailbox(
      MailboxId(Id('team')),
      namespace: Namespace('TeamMailbox[team@domain.tld]'),
    );

    Future<PreferencesController> initWithCachedMailboxes(
      _FakeGetCachedMailboxesInteractor interactor, {
      bool hasSession = true,
    }) async {
      dashboardController
        ..accountId.value = myAccountId
        ..session = hasSession ? SessionFixtures.aliceSession : null;
      final preferences = PreferencesController(
        _PendingGetServerSettingInteractor(),
        _SilentGetLocalSettingsInteractor(),
        PreferenceOptionRegistry([]),
        getCachedMailboxesInteractor: interactor,
      )..onInit();
      addTearDown(preferences.onClose);
      await pumpEventQueue();
      return preferences;
    }

    GetAllMailboxSuccess listOf(List<PresentationMailbox> mailboxes) =>
        GetAllMailboxSuccess(mailboxList: mailboxes, currentMailboxState: null);

    test('SHOULD read my cached mailboxes and flag a team mailbox WHEN one is a team mailbox root', () async {
      final interactor = _FakeGetCachedMailboxesInteractor(Right(listOf([inbox, teamRoot])));

      final preferences = await initWithCachedMailboxes(interactor);

      expect(interactor.calls, [myAccountId]);
      expect(preferences.hasTeamMailbox.value, isTrue);
    });

    test('SHOULD NOT flag a team mailbox WHEN the cached list has only personal folders', () async {
      final preferences = await initWithCachedMailboxes(
        _FakeGetCachedMailboxesInteractor(Right(listOf([inbox]))),
      );

      expect(preferences.hasTeamMailbox.value, isFalse);
    });

    test('SHOULD NOT flag a team mailbox WHEN the cached list fails to load', () async {
      final preferences = await initWithCachedMailboxes(
        _FakeGetCachedMailboxesInteractor(Left(GetAllMailboxFailure(Exception('offline')))),
      );

      expect(preferences.hasTeamMailbox.value, isFalse);
    });

    test('SHOULD NOT read the mailboxes WHEN no session is known', () async {
      final interactor = _FakeGetCachedMailboxesInteractor(Right(listOf([teamRoot])));

      final preferences = await initWithCachedMailboxes(interactor, hasSession: false);

      expect(interactor.calls, isEmpty);
      expect(preferences.hasTeamMailbox.value, isFalse);
    });

    test('SHOULD keep showing the settings progress WHEN the mailbox list loads first', () async {
      final preferences = await initWithCachedMailboxes(
        _FakeGetCachedMailboxesInteractor(Right(listOf([teamRoot]))),
      );

      expect(preferences.hasTeamMailbox.value, isTrue);
      expect(preferences.isLoading, isTrue);
    });
  });
}
