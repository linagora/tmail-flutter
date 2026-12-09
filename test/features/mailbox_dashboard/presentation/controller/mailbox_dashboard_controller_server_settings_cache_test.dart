import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_preferences_setting_extension.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/notifier/server_settings_cache_notifier.dart';

import 'mailbox_dashboard_controller_test_harness.dart';

void main() {
  setUpMailboxDashboardControllerTest();

  final myAccountId = AccountId(Id('my-account-id'));
  late ProviderContainer container;
  late ServerSettingsCache cache;

  setUp(() {
    container = ProviderContainer();
    cache = Get.put<ServerSettingsCache>(RiverpodServerSettingsCache(container));
  });

  tearDown(() {
    Get.delete<ServerSettingsCache>(force: true);
    container.dispose();
  });

  test('SHOULD cache the fetched options for the shown account WHEN nothing fresh is cached', () {
    final options = TMailServerSettingOptions(alwaysReadReceipts: true);
    mailboxDashboardController.accountId.value = myAccountId;

    mailboxDashboardController.applyServerSettings(options);

    expect(cache.freshOptionsOf(myAccountId), options);
  });

  test('SHOULD NOT overwrite options saved meanwhile WHEN a fetch started earlier lands later', () {
    final saved = TMailServerSettingOptions(alwaysReadReceipts: true);
    mailboxDashboardController.accountId.value = myAccountId;
    cache.store(myAccountId, saved);

    mailboxDashboardController.applyServerSettings(TMailServerSettingOptions(alwaysReadReceipts: false));

    expect(cache.freshOptionsOf(myAccountId), saved);
  });

  test('SHOULD NOT cache anything WHEN no account is shown', () {
    mailboxDashboardController.applyServerSettings(TMailServerSettingOptions(alwaysReadReceipts: true));

    expect(container.read(serverSettingsCacheProvider), isNull);
  });
}
