import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/notifier/server_settings_cache_notifier.dart';

void main() {
  late ProviderContainer container;

  final myAccountId = AccountId(Id('my-account-id'));
  final otherAccountId = AccountId(Id('other-account-id'));
  final options = TMailServerSettingOptions(alwaysReadReceipts: true);
  final readAt = DateTime(2026, 1, 1, 9);

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  ServerSettingsCacheNotifier notifierOf() =>
      container.read(serverSettingsCacheProvider.notifier);

  test('has nothing before any settings are stored', () {
    expect(notifierOf().freshOptionsOf(myAccountId, now: readAt), isNull);
  });

  test('gives the stored options back while they are younger than maxAge', () {
    notifierOf().store(myAccountId, options, readAt: readAt);

    final justBeforeExpiry = readAt
        .add(ServerSettingsCacheNotifier.maxAge)
        .subtract(const Duration(seconds: 1));

    expect(notifierOf().freshOptionsOf(myAccountId, now: justBeforeExpiry), options);
  });

  test('should not give the options back once they are maxAge old', () {
    notifierOf().store(myAccountId, options, readAt: readAt);

    final atExpiry = readAt.add(ServerSettingsCacheNotifier.maxAge);

    expect(notifierOf().freshOptionsOf(myAccountId, now: atExpiry), isNull);
  });

  test('should not give the options of another account back', () {
    notifierOf().store(myAccountId, options, readAt: readAt);

    expect(notifierOf().freshOptionsOf(otherAccountId, now: readAt), isNull);
  });

  test('a later store replaces the earlier options', () {
    final updated = TMailServerSettingOptions(alwaysReadReceipts: false);
    notifierOf().store(myAccountId, options, readAt: readAt);
    notifierOf().store(myAccountId, updated, readAt: readAt);

    expect(notifierOf().freshOptionsOf(myAccountId, now: readAt), updated);
  });

  test('storeUnlessFresh should not replace options that are still fresh', () {
    notifierOf().store(myAccountId, options);

    notifierOf().storeUnlessFresh(myAccountId, TMailServerSettingOptions(alwaysReadReceipts: false));

    expect(notifierOf().freshOptionsOf(myAccountId), options);
  });

  test('storeUnlessFresh stores the options when nothing fresh is cached for the account', () {
    notifierOf().store(otherAccountId, TMailServerSettingOptions(alwaysReadReceipts: false));

    notifierOf().storeUnlessFresh(myAccountId, options);

    expect(notifierOf().freshOptionsOf(myAccountId), options);
  });

  test('storeUnlessFresh replaces options older than maxAge', () {
    notifierOf().store(
      myAccountId,
      TMailServerSettingOptions(alwaysReadReceipts: false),
      readAt: DateTime.now().subtract(ServerSettingsCacheNotifier.maxAge),
    );

    notifierOf().storeUnlessFresh(myAccountId, options);

    expect(notifierOf().freshOptionsOf(myAccountId), options);
  });

  test('clear drops the stored options', () {
    notifierOf().store(myAccountId, options, readAt: readAt);
    notifierOf().clear();

    expect(notifierOf().freshOptionsOf(myAccountId, now: readAt), isNull);
  });
}
