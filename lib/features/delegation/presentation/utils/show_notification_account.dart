import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switch_failure_toast.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/start_on_account.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';

/// Shows the account of a tapped notification before its email opens (ADR-0114 Sync).
/// [notificationAccountId] null means my own account. Returns false, after its toast, when the tap is dropped.
Future<bool> showNotificationAccount({
  required BuildContext context,
  required AccountId? notificationAccountId,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final shown = container.read(activeAccountProvider);
  if (shown == null) return notificationAccountId == null;
  final targetAccountId = notificationAccountId ?? shown.personalAccountId;
  if (targetAccountId == shown.accountId) return true;

  final result = await container
      .read(accountSwitchProvider.notifier)
      .switchTo(targetAccountId, container.read(accountSwitchViewFactoryProvider)(context));
  if (result is AccountSwitched) return true;
  if (!context.mounted) return false;

  final returningToMine = targetAccountId == shown.personalAccountId;
  showAccountStartToast(
    context: context,
    appToast: container.read(appToastProvider),
    args: AccountSwitchFailureToastArgs(
      result: result,
      ownerDisplayName: _ownerDisplayName(container, shown.session, targetAccountId),
      returningToMine: returningToMine,
    ),
  );
  return false;
}

String _ownerDisplayName(ProviderContainer container, Session session, AccountId accountId) {
  final address = session.accounts[accountId]?.name.value;
  if (address == null) return accountId.id.value;
  return loadedContactNameOrAddress(container, session, address);
}
