import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/notifier/server_settings_cache_notifier.dart';

/// The GetX access to the shared server settings cache (ADR-0092).
abstract interface class ServerSettingsCache {
  void store(AccountId accountId, TMailServerSettingOptions options);

  void storeUnlessFresh(AccountId accountId, TMailServerSettingOptions options);

  TMailServerSettingOptions? freshOptionsOf(AccountId accountId);

  void clear();
}

class RiverpodServerSettingsCache implements ServerSettingsCache {
  final ProviderContainer _container;

  const RiverpodServerSettingsCache(this._container);

  ServerSettingsCacheNotifier get _notifier =>
      _container.read(serverSettingsCacheProvider.notifier);

  @override
  void store(AccountId accountId, TMailServerSettingOptions options) =>
      _notifier.store(accountId, options);

  @override
  void storeUnlessFresh(AccountId accountId, TMailServerSettingOptions options) =>
      _notifier.storeUnlessFresh(accountId, options);

  @override
  TMailServerSettingOptions? freshOptionsOf(AccountId accountId) =>
      _notifier.freshOptionsOf(accountId);

  @override
  void clear() => _notifier.clear();
}
