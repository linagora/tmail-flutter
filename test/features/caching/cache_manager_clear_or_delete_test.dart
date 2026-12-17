import 'package:core/utils/file_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/caching/clients/account_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/email_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/fcm_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/firebase_registration_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/mailbox_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/new_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/oidc_configuration_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/opened_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/sending_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/session_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/state_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/token_oidc_cache_client.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/manager/session_cache_manger.dart';
import 'package:tmail_ui_user/features/login/data/local/account_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/oidc_configuration_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/local/token_oidc_cache_manager.dart';
import 'package:tmail_ui_user/features/mailbox/data/local/mailbox_cache_manager.dart';
import 'package:tmail_ui_user/features/mailbox/data/local/state_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/new_email_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/opened_email_cache_manager.dart';
import 'package:tmail_ui_user/features/offline_mode/manager/sending_email_cache_manager.dart';
import 'package:tmail_ui_user/features/push_notification/data/local/fcm_cache_manager.dart';
import 'package:tmail_ui_user/features/thread/data/local/email_cache_manager.dart';
import 'package:tmail_ui_user/features/caching/exceptions/cache_clear_exception.dart';

/// Records which clear a manager asked for, without touching Hive.
mixin _RecordsClears<T> on HiveCacheClient<T> {
  final calls = <String>[];
  Object? clearError;

  @override
  Future<void> clearAllData({bool isolated = true}) async =>
      calls.add('clearAllData');

  @override
  Future<void> clearAllDataOrDeleteBox({bool isolated = true}) async {
    calls.add('clearAllDataOrDeleteBox');
    if (clearError case final error?) throw error;
  }
}

class _EmailClient extends EmailCacheClient with _RecordsClears {}

class _SessionClient extends SessionHiveCacheClient with _RecordsClears {}

class _AccountClient extends AccountCacheClient with _RecordsClears {}

class _TokenOidcClient extends TokenOidcCacheClient with _RecordsClears {}

class _OidcConfigurationClient extends OidcConfigurationCacheClient
    with _RecordsClears {}

class _MailboxClient extends MailboxCacheClient with _RecordsClears {}

class _StateClient extends StateCacheClient with _RecordsClears {}

class _NewEmailClient extends NewEmailHiveCacheClient with _RecordsClears {}

class _OpenedEmailClient extends OpenedEmailHiveCacheClient with _RecordsClears {}

class _SendingEmailClient extends SendingEmailHiveCacheClient with _RecordsClears {}

class _FcmClient extends FcmCacheClient with _RecordsClears {}

class _FirebaseRegistrationClient extends FirebaseRegistrationCacheClient
    with _RecordsClears {}

const _clearOrDelete = ['clearAllDataOrDeleteBox'];

/// Every manager clears through [HiveCacheClient.clearAllDataOrDeleteBox], so
/// on mobile a box that cannot be cleared is deleted from disk instead of
/// keeping the previous account's data.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('EmailCacheManager.clear deletes a box it cannot clear', () async {
    final client = _EmailClient();
    await EmailCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('SessionCacheManager.clear deletes a box it cannot clear', () async {
    final client = _SessionClient();
    await SessionCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('AccountCacheManager.clear deletes a box it cannot clear', () async {
    final client = _AccountClient();
    await AccountCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('TokenOidcCacheManager.clear deletes a box it cannot clear', () async {
    final client = _TokenOidcClient();
    await TokenOidcCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('OidcConfigurationCacheManager.clear deletes a box it cannot clear', () async {
    SharedPreferences.setMockInitialValues({});
    final client = _OidcConfigurationClient();
    await OidcConfigurationCacheManager(
      await SharedPreferences.getInstance(),
      client,
    ).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('MailboxCacheManager.clear deletes a box it cannot clear', () async {
    final client = _MailboxClient();
    await MailboxCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('StateCacheManager.clear deletes a box it cannot clear', () async {
    final client = _StateClient();
    await StateCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('NewEmailCacheManager.clear deletes a box it cannot clear', () async {
    final client = _NewEmailClient();
    await NewEmailCacheManager(client, FileUtils()).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('OpenedEmailCacheManager.clear deletes a box it cannot clear', () async {
    final client = _OpenedEmailClient();
    await OpenedEmailCacheManager(client, FileUtils()).clear();
    expect(client.calls, _clearOrDelete);
  });

  test('SendingEmailCacheManager.clear deletes a box it cannot clear', () async {
    final client = _SendingEmailClient();
    await SendingEmailCacheManager(client).clear();
    expect(client.calls, _clearOrDelete);
  });

  group('FCMCacheManager', () {
    late _FcmClient fcm;
    late _FirebaseRegistrationClient registration;
    late FCMCacheManager manager;

    setUp(() {
      fcm = _FcmClient();
      registration = _FirebaseRegistrationClient();
      manager = FCMCacheManager(fcm, registration);
    });

    test('clear deletes both boxes it cannot clear', () async {
      await manager.clear();
      expect(fcm.calls, _clearOrDelete);
      expect(registration.calls, _clearOrDelete);
    });

    test('clear names both boxes it left on disk', () async {
      final fcmError = StateError('fcm box left on disk');
      final registrationError = StateError('registration box left on disk');
      fcm.clearError = fcmError;
      registration.clearError = registrationError;

      await expectLater(
        manager.clear(),
        throwsA(isA<CacheClearException>()
            .having((error) => error.errors, 'errors', [fcmError, registrationError])),
      );
    });

    test('clearAllStateToRefresh deletes the state box it cannot clear', () async {
      await manager.clearAllStateToRefresh();
      expect(fcm.calls, _clearOrDelete);
      expect(registration.calls, isEmpty);
    });
  });
}
