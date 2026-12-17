import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:core/utils/file_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:tmail_ui_user/features/caching/clients/hive_cache_version_client.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_config.dart';
import 'package:tmail_ui_user/features/caching/manager/sentry_configuration_cache_manager.dart';
import 'package:tmail_ui_user/features/caching/manager/session_cache_manger.dart';
import 'package:tmail_ui_user/features/caching/utils/caching_constants.dart';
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
import 'package:tmail_ui_user/features/caching/exceptions/cache_clear_exception.dart';

class CachingManager {
  final MailboxCacheManager _mailboxCacheManager;
  final StateCacheManager _stateCacheManager;
  final EmailCacheManager _emailCacheManager;
  final RecentSearchCacheManager _recentSearchCacheManager;
  final RecentLoginUrlCacheManager _recentLoginUrlCacheManager;
  final RecentLoginUsernameCacheManager _recentLoginUsernameCacheManager;
  final AccountCacheManager _accountCacheManager;
  final FCMCacheManager _fcmCacheManager;
  final HiveCacheVersionClient _hiveCacheVersionClient;
  final NewEmailCacheManager _newEmailCacheManager;
  final OpenedEmailCacheManager _openedEmailCacheManager;
  final FileUtils _fileUtils;
  final SendingEmailCacheManager _sendingEmailCacheManager;
  final SessionCacheManager _sessionCacheManager;
  final KeychainSharingManager _keychainSharingManager;
  final TokenOidcCacheManager _tokenOidcCacheManager;
  final OidcConfigurationCacheManager _oidcConfigurationCacheManager;
  final EncryptionKeyCacheManager _encryptionKeyCacheManager;
  final AuthenticationInfoCacheManager _authenticationInfoCacheManager;
  final SentryConfigurationCacheManager? _sentryConfigurationCacheManager;

  CachingManager(
    this._mailboxCacheManager,
    this._stateCacheManager,
    this._emailCacheManager,
    this._recentSearchCacheManager,
    this._recentLoginUrlCacheManager,
    this._recentLoginUsernameCacheManager,
    this._accountCacheManager,
    this._fcmCacheManager,
    this._hiveCacheVersionClient,
    this._newEmailCacheManager,
    this._openedEmailCacheManager,
    this._fileUtils,
    this._sendingEmailCacheManager,
    this._sessionCacheManager,
    this._keychainSharingManager,
    this._tokenOidcCacheManager,
    this._oidcConfigurationCacheManager,
    this._encryptionKeyCacheManager,
    this._authenticationInfoCacheManager, {
    SentryConfigurationCacheManager? sentryConfigurationCacheManager,
  }) : _sentryConfigurationCacheManager = sentryConfigurationCacheManager;

  Future<void> clearAll() async {
    try {
      await clearAllOrThrow();
    } catch (e) {
      logWarning('CachingManager::clearAll: Cannot clear all cache: $e');
    }
  }

  /// Clears the mail and account caches, waits for every one of them, and
  /// throws if any box was neither cleared nor deleted, so the account's data
  /// is still on disk.
  Future<void> clearAllOrThrow() =>
      _waitForAll([..._mailDataClears(), ..._accountDataClears()]);

  Future<void> clearMailDataCached() async {
    try {
      await _mailDataClears().wait;
    } catch (e) {
      logWarning('CachingManager::clearMailDataCached: Cannot clear mail data cache: $e');
    }
  }

  /// Started together and awaited in full: returning while one is still
  /// running would let the session end close Hive underneath it.
  List<Future<void>> _mailDataClears() => [
        _stateCacheManager.clear(),
        _mailboxCacheManager.clear(),
        _emailCacheManager.clear(),
        _fcmCacheManager.clear(),
        if (PlatformInfo.isMobile) ...[
          ..._detailedEmailClears(),
          _sendingEmailCacheManager.clear(),
          _sessionCacheManager.clear(),
        ],
        if (PlatformInfo.isIOS) _keychainSharingManager.delete(),
      ];

  /// Waits for every clear, then throws a [CacheClearException] naming each
  /// one that failed, where a `ParallelWaitError` would show only the first.
  Future<void> _waitForAll(List<Future<void>> clears) async {
    try {
      await clears.wait;
    } on ParallelWaitError<List<void>, List<AsyncError?>> catch (error) {
      final failures = error.errors.nonNulls.toList();
      Error.throwWithStackTrace(
        CacheClearException([for (final failure in failures) failure.error]),
        failures.first.stackTrace,
      );
    }
  }

  /// Web basic auth: invalidates the login copies held by other tabs.
  void revokeOtherTabs() => _authenticationInfoCacheManager.revokeOtherTabs();

  List<Future<void>> _accountDataClears() => [
        _accountCacheManager.clear(),
        _oidcConfigurationCacheManager.clear(),
        _tokenOidcCacheManager.clear(),
        _authenticationInfoCacheManager.clear(),
        if (PlatformInfo.isMobile && _sentryConfigurationCacheManager != null)
          _sentryConfigurationCacheManager.clearSentryConfiguration(),
      ];

  Future<void> clearAllEmailAndStateCache() async {
    try {
      await Future.wait([
        _emailCacheManager.clear(),
        _stateCacheManager.clear(),
        _clearFCMStateCache(),
        if (PlatformInfo.isMobile)
          clearDetailedEmailCache(),
      ]);
    } catch (e) {
      logWarning('CachingManager::clearAllEmailAndStateCache: Cannot clear email and state cache: $e');
    }
  }

  Future<void> clearDetailedEmailCache() async {
    try {
      await Future.wait(_detailedEmailClears());
    } catch (e) {
      logWarning('CachingManager::clearDetailedEmailCache: Cannot clear detailed email cache: $e');
    }
  }

  List<Future<void>> _detailedEmailClears() => [
        _newEmailCacheManager.clear(),
        _openedEmailCacheManager.clear(),
        _clearEmailContentFileInStorage(),
      ];

  Future<void> _clearEmailContentFileInStorage() async {
    try {
      await Future.wait([
        _fileUtils.removeFolder(
          CachingConstants.openedEmailContentFolderName,
        ),
        _fileUtils.removeFolder(
          CachingConstants.newEmailsContentFolderName,
        ),
      ]);
    } catch (e) {
      logWarning(
        'CachingManager::_clearEmailContentFileInStorage: Cannot clear file in storage: $e',
      );
    }
  }

  Future<void> _clearFCMStateCache() async {
    try {
      await _fcmCacheManager.clear();
    } catch (e) {
      logWarning('CachingManager::_clearFCMStateCache: Cannot clear fcm state cache: $e');
    }
  }

  Future<void> clearMailboxAndStateCache() async {
    try {
      await Future.wait([
        _mailboxCacheManager.clear(),
        _stateCacheManager.clear(),
      ], eagerError: true);
    } catch (e) {
      logWarning('CachingManager::clearMailboxAndStateCache: Cannot clear mailbox cache: $e');
    }
  }

  Future<bool> storeCacheVersion(int newVersion) async {
    log('CachingManager::storeCacheVersion():newVersion = $newVersion');
    return _hiveCacheVersionClient.storeVersion(newVersion);
  }

  Future<int?> getLatestVersion() {
    return _hiveCacheVersionClient.getLatestVersion();
  }

  Future<void> closeHive({bool isolated = true}) =>
      HiveCacheConfig.instance.closeHive(isolated: isolated);

  Future<void> clearLoginRecentData() async {
    await Future.wait([
      _recentLoginUrlCacheManager.clear(),
      _recentLoginUsernameCacheManager.clear(),
    ]);
  }

  Future<void> clearRecentSearchData() async {
    await _recentSearchCacheManager.clear();
  }

  Future<void> migrateHiveToIsolatedHive() async {
    await Future.wait([
      _tokenOidcCacheManager.migrateHiveToIsolatedHive(),
      _accountCacheManager.migrateHiveToIsolatedHive(),
      _fcmCacheManager.migrateHiveToIsolatedHive(),
      _oidcConfigurationCacheManager.migrateHiveToIsolatedHive(),
      _encryptionKeyCacheManager.migrateHiveToIsolatedHive(),
      _authenticationInfoCacheManager.migrateHiveToIsolatedHive(),
      _recentLoginUrlCacheManager.migrateHiveToIsolatedHive(),
      _recentLoginUsernameCacheManager.migrateHiveToIsolatedHive(),
      _recentSearchCacheManager.migrateHiveToIsolatedHive(),
      if (PlatformInfo.isMobile)
        ...[
          _sessionCacheManager.migrateHiveToIsolatedHive(),
          _sendingEmailCacheManager.migrateHiveToIsolatedHive(),
        ]
    ]);
  }
}
