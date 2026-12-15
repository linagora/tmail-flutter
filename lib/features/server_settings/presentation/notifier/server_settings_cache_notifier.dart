import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/model/cached_server_settings.dart';

part 'server_settings_cache_notifier.g.dart';

/// The server settings last read or saved for the signed-in user, shared by every screen so opening one does not read them again.
@Riverpod(keepAlive: true)
class ServerSettingsCacheNotifier extends _$ServerSettingsCacheNotifier {
  /// Past this age a reader fetches again, so a change made on another device shows up.
  static const maxAge = Duration(minutes: 5);

  @override
  CachedServerSettings? build() => null;

  void store(AccountId accountId, TMailServerSettingOptions options, {DateTime? readAt}) {
    state = CachedServerSettings(
      accountId: accountId,
      options: options,
      readAt: readAt ?? DateTime.now(),
    );
  }

  /// For a background read whose request may have started before a newer save landed.
  void storeUnlessFresh(AccountId accountId, TMailServerSettingOptions options) {
    if (freshOptionsOf(accountId) != null) return;
    store(accountId, options);
  }

  TMailServerSettingOptions? freshOptionsOf(AccountId accountId, {DateTime? now}) {
    final cached = state;
    if (cached == null || cached.accountId != accountId) return null;

    final age = (now ?? DateTime.now()).difference(cached.readAt);
    return age < maxAge ? cached.options : null;
  }

  void clear() => state = null;
}
