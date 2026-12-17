import 'dart:async';

import 'package:core/utils/file_utils.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/clients/hive_cache_version_client.dart';
import 'package:tmail_ui_user/features/caching/manager/sentry_configuration_cache_manager.dart';
import 'package:tmail_ui_user/features/caching/manager/session_cache_manger.dart';
import 'package:tmail_ui_user/features/cleanup/data/local/recent_login_url_cache_manager.dart';
import 'package:tmail_ui_user/features/cleanup/data/local/recent_login_username_cache_manager.dart';
import 'package:tmail_ui_user/features/cleanup/data/local/recent_search_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/account_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/authentication_info_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/encryption_key_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/oidc_configuration_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/token_oidc_cache_manager.dart';
import 'package:tmail_ui_user/features/mailbox/data/local/mailbox_cache_manager.dart';
import 'package:tmail_ui_user/features/mailbox/data/local/state_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/new_email_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/opened_email_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/sending_email_cache_manager.dart';
import 'package:tmail_ui_user/features/push_notification/data/keychain/keychain_sharing_manager.dart';
import 'package:tmail_ui_user/features/push_notification/data/local/fcm_cache_manager.dart';
import 'package:tmail_ui_user/features/thread/data/local/email_cache_manager.dart';
import 'package:tmail_ui_user/features/caching/utils/caching_constants.dart';
import 'package:tmail_ui_user/features/caching/exceptions/cache_clear_exception.dart';

import 'caching_manager_clear_test.mocks.dart';

@GenerateNiceMocks([
  MockSpec<MailboxCacheManager>(),
  MockSpec<StateCacheManager>(),
  MockSpec<EmailCacheManager>(),
  MockSpec<RecentSearchCacheManager>(),
  MockSpec<RecentLoginUrlCacheManager>(),
  MockSpec<RecentLoginUsernameCacheManager>(),
  MockSpec<AccountCacheManager>(),
  MockSpec<FCMCacheManager>(),
  MockSpec<HiveCacheVersionClient>(),
  MockSpec<NewEmailCacheManager>(),
  MockSpec<OpenedEmailCacheManager>(),
  MockSpec<FileUtils>(),
  MockSpec<SendingEmailCacheManager>(),
  MockSpec<SessionCacheManager>(),
  MockSpec<KeychainSharingManager>(),
  MockSpec<TokenOidcCacheManager>(),
  MockSpec<OidcConfigurationCacheManager>(),
  MockSpec<EncryptionKeyCacheManager>(),
  MockSpec<AuthenticationInfoCacheManager>(),
  MockSpec<SentryConfigurationCacheManager>(),
])
class _WarningRecorder extends LogHandler {
  final messages = <String>[];

  @override
  bool acceptsLevel(Level level) => level == Level.warning;

  @override
  void handle(LogRecord record) => messages.add(record.rawMessage);
}

void main() {
  late MockMailboxCacheManager mailbox;
  late MockStateCacheManager state;
  late MockEmailCacheManager email;
  late MockAccountCacheManager account;
  late MockFCMCacheManager fcm;
  late MockNewEmailCacheManager newEmail;
  late MockOpenedEmailCacheManager openedEmail;
  late MockFileUtils fileUtils;
  late MockSendingEmailCacheManager sendingEmail;
  late MockSessionCacheManager session;
  late MockTokenOidcCacheManager tokenOidc;
  late MockOidcConfigurationCacheManager oidcConfiguration;
  late MockAuthenticationInfoCacheManager authenticationInfo;
  late MockSentryConfigurationCacheManager sentryConfiguration;
  late MockKeychainSharingManager keychain;
  late CachingManager cachingManager;

  /// Every Hive-backed clear the manager runs on a web or desktop logout.
  List<Future<void> Function()> webClears() => [
        state.clear,
        mailbox.clear,
        email.clear,
        fcm.clear,
        account.clear,
        oidcConfiguration.clear,
        tokenOidc.clear,
        authenticationInfo.clear,
      ];

  setUp(() {
    mailbox = MockMailboxCacheManager();
    state = MockStateCacheManager();
    email = MockEmailCacheManager();
    account = MockAccountCacheManager();
    fcm = MockFCMCacheManager();
    newEmail = MockNewEmailCacheManager();
    openedEmail = MockOpenedEmailCacheManager();
    fileUtils = MockFileUtils();
    sendingEmail = MockSendingEmailCacheManager();
    session = MockSessionCacheManager();
    tokenOidc = MockTokenOidcCacheManager();
    oidcConfiguration = MockOidcConfigurationCacheManager();
    authenticationInfo = MockAuthenticationInfoCacheManager();
    sentryConfiguration = MockSentryConfigurationCacheManager();
    keychain = MockKeychainSharingManager();

    for (final clear in webClears()) {
      when(clear()).thenAnswer((_) async {});
    }

    cachingManager = CachingManager(
      mailbox,
      state,
      email,
      MockRecentSearchCacheManager(),
      MockRecentLoginUrlCacheManager(),
      MockRecentLoginUsernameCacheManager(),
      account,
      fcm,
      MockHiveCacheVersionClient(),
      newEmail,
      openedEmail,
      fileUtils,
      sendingEmail,
      session,
      keychain,
      tokenOidc,
      oidcConfiguration,
      MockEncryptionKeyCacheManager(),
      authenticationInfo,
      sentryConfigurationCacheManager: sentryConfiguration,
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('clearAllOrThrow', () {
    test('clears every mail and account cache', () async {
      await cachingManager.clearAllOrThrow();

      for (final clear in webClears()) {
        verify(clear()).called(1);
      }
    });

    test('fails when a cache could be neither cleared nor deleted', () async {
      final boxError = StateError('mailbox box left on disk');
      when(mailbox.clear()).thenAnswer((_) => Future.error(boxError));

      await expectLater(
        cachingManager.clearAllOrThrow(),
        throwsA(isA<CacheClearException>()
            .having((error) => error.errors, 'errors', [boxError])),
      );
    });

    test('names every cache left on disk, not only the first', () async {
      final mailboxError = StateError('mailbox box left on disk');
      final accountError = StateError('account box left on disk');
      when(mailbox.clear()).thenAnswer((_) => Future.error(mailboxError));
      when(account.clear()).thenAnswer((_) => Future.error(accountError));

      await expectLater(
        cachingManager.clearAllOrThrow(),
        throwsA(isA<CacheClearException>()
            .having((error) => error.errors, 'errors', [mailboxError, accountError])
            .having((error) => error.toString(), 'message',
                allOf(contains('mailbox box'), contains('account box')))),
      );
    });

    test('still clears the other caches when one fails', () async {
      when(mailbox.clear()).thenAnswer((_) => Future.error(StateError('broken')));

      await expectLater(cachingManager.clearAllOrThrow(), throwsA(anything));

      for (final clear in webClears()) {
        verify(clear()).called(1);
      }
    });

    test('settles only after every clear settled, even once one has failed, '
        'so closing Hive next never lands on a clear still running', () async {
      final slowTokenClear = Completer<void>();
      when(mailbox.clear()).thenAnswer((_) => Future.error(StateError('broken')));
      when(tokenOidc.clear()).thenAnswer((_) => slowTokenClear.future);

      var settled = false;
      final result = cachingManager.clearAllOrThrow()
        ..then((_) {}, onError: (_) {})
        ..whenComplete(() => settled = true).ignore();
      await pumpEventQueue();

      expect(settled, isFalse,
          reason: 'the token box is still being cleared');

      slowTokenClear.complete();
      await expectLater(result, throwsA(anything));
      expect(settled, isTrue);
    });

    test('also clears the mobile-only caches and files on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      for (final clear in [
        newEmail.clear,
        openedEmail.clear,
        sendingEmail.clear,
        session.clear,
        sentryConfiguration.clearSentryConfiguration,
      ]) {
        when(clear()).thenAnswer((_) async {});
      }

      await cachingManager.clearAllOrThrow();

      verify(newEmail.clear()).called(1);
      verify(openedEmail.clear()).called(1);
      verify(sendingEmail.clear()).called(1);
      verify(session.clear()).called(1);
      verify(sentryConfiguration.clearSentryConfiguration()).called(1);
      verify(fileUtils.removeFolder(any)).called(2);
    });

    test('also deletes the shared keychain entry on iOS, not on Android', () async {
      for (final clear in [
        newEmail.clear,
        openedEmail.clear,
        sendingEmail.clear,
        session.clear,
        sentryConfiguration.clearSentryConfiguration,
      ]) {
        when(clear()).thenAnswer((_) async {});
      }
      when(keychain.delete()).thenAnswer((_) async {});

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await cachingManager.clearAllOrThrow();
      verifyNever(keychain.delete());

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await cachingManager.clearAllOrThrow();
      verify(keychain.delete()).called(1);
    });

    test('fails on Android when a mobile-only cache is left on disk', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      when(sendingEmail.clear())
          .thenAnswer((_) => Future.error(StateError('outbox left on disk')));

      await expectLater(cachingManager.clearAllOrThrow(), throwsA(anything));
    });
  });

  group('clearAll', () {
    test('logs instead of throwing when a cache is left on disk', () async {
      when(account.clear()).thenAnswer((_) => Future.error(StateError('broken')));

      await expectLater(cachingManager.clearAll(), completes);

      for (final clear in webClears()) {
        verify(clear()).called(1);
      }
    });
  });

  group('clearMailDataCached', () {
    test('clears the mail caches only, keeping the credentials', () async {
      await cachingManager.clearMailDataCached();

      verify(state.clear()).called(1);
      verify(mailbox.clear()).called(1);
      verify(email.clear()).called(1);
      verify(fcm.clear()).called(1);
      verifyNever(account.clear());
      verifyNever(tokenOidc.clear());
      verifyNever(authenticationInfo.clear());
      verifyNever(oidcConfiguration.clear());
    });

    test('waits for the other clears after one failed, then logs it', () async {
      final slowEmailClear = Completer<void>();
      when(state.clear()).thenAnswer((_) => Future.error(StateError('broken')));
      when(email.clear()).thenAnswer((_) => slowEmailClear.future);

      var settled = false;
      final result = cachingManager.clearMailDataCached()
        ..whenComplete(() => settled = true).ignore();
      await pumpEventQueue();

      expect(settled, isFalse);

      slowEmailClear.complete();
      await expectLater(result, completes);
      expect(settled, isTrue);
    });
  });

  group('clearMailDataCached logging', () {
    late _WarningRecorder recorder;

    setUp(() {
      recorder = _WarningRecorder();
      AppLoggerRegistry.instance.registerHandler(recorder);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
    });

    test('logs every mail cache left on disk, not only the first', () async {
      when(state.clear()).thenAnswer((_) => Future.error(StateError('state box left on disk')));
      when(mailbox.clear()).thenAnswer((_) => Future.error(StateError('mailbox box left on disk')));

      await cachingManager.clearMailDataCached();

      expect(
        recorder.messages.where((message) => message.contains('clearMailDataCached')),
        [allOf(contains('state box'), contains('mailbox box'))],
      );
    });
  });

  test('clearAllOrThrow lists the boxes a manager failed on, not the manager error', () async {
    final fcmBoxError = StateError('fcm box left on disk');
    final registrationBoxError = StateError('registration box left on disk');
    when(fcm.clear()).thenAnswer(
        (_) => Future.error(CacheClearException([fcmBoxError, registrationBoxError])));

    await expectLater(
      cachingManager.clearAllOrThrow(),
      throwsA(isA<CacheClearException>()
          .having((error) => error.errors, 'errors', [fcmBoxError, registrationBoxError])),
    );
  });

  group('clearDetailedEmailCache', () {
    setUp(() {
      when(newEmail.clear()).thenAnswer((_) async {});
      when(openedEmail.clear()).thenAnswer((_) async {});
      when(fileUtils.removeFolder(any)).thenAnswer((_) async {});
    });

    test('clears the new and opened email boxes and their content folders', () async {
      await cachingManager.clearDetailedEmailCache();

      verify(newEmail.clear()).called(1);
      verify(openedEmail.clear()).called(1);
      verify(fileUtils.removeFolder(CachingConstants.newEmailsContentFolderName)).called(1);
      verify(fileUtils.removeFolder(CachingConstants.openedEmailContentFolderName)).called(1);
    });

    test('still clears the opened email box when the new email box fails', () async {
      when(newEmail.clear()).thenAnswer((_) async => throw Exception('corrupt'));

      await expectLater(cachingManager.clearDetailedEmailCache(), completes);

      verify(openedEmail.clear()).called(1);
      verify(fileUtils.removeFolder(any)).called(2);
    });
  });
}
