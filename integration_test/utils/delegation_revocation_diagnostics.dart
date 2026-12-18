import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/session_reload_notifier.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

import 'jmap/jmap_test_client.dart';

// debugPrint: app logs do not reach the CI console.
Future<void> printAccessEndedDiag(String ownerAddress) async {
  final dashboard = Get.find<MailboxDashBoardController>();
  final reload = appProviderContainer.read(sessionReloadProvider);
  debugPrintSynchronously(
    '[ACCESS ENDED DIAG ${DateTime.now().toUtc().toIso8601String()}] '
    'owner=$ownerAddress shown=${dashboard.activeAccountId?.id.value} '
    'appSession=${_names(dashboard.sessionCurrent)} '
    'lastReload=${reload == null ? 'none' : _names(reload.session)} '
    'server=${await _serverAccounts()} '
    'switching=${appProviderContainer.read(accountSwitchProvider).isSwitching} '
    'activeDelegated=${appProviderContainer.read(activeAccountProvider)?.isDelegated}',
  );
}

String _names(Session? session) => session == null
    ? 'null'
    : '[${session.accounts.values.map((account) => account.name.value).join(', ')}]';

Future<String> _serverAccounts() async {
  try {
    return _names((await JmapTestClient.current()).session);
  } catch (e) {
    return 'server read failed: $e';
  }
}
