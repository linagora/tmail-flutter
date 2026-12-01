import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/account_switch_failure_toast.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

/// Shows the account of a start (web URL, remembered mobile account) through a switch (ADR-0114 Start on a delegated account).
/// Returns false when mine stays shown, after its toast.
Future<bool> startOnAccount({
  required BuildContext context,
  required AccountId accountId,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final result = await container
      .read(accountSwitchProvider.notifier)
      .switchTo(accountId, container.read(accountSwitchViewFactoryProvider)(context));
  if (result is AccountSwitched) return true;
  if (!context.mounted) return false;

  showAccountStartToast(
    context: context,
    appToast: container.read(appToastProvider),
    args: AccountSwitchFailureToastArgs(
      result: result,
      ownerDisplayName: _ownerDisplayName(container, accountId),
    ),
  );
  return false;
}

/// An account the start cannot show gets the info toast, a switch that ran gets the switch toasts.
void showAccountStartToast({
  required BuildContext context,
  required AppToast appToast,
  required AccountSwitchFailureToastArgs args,
}) {
  final result = args.result;
  if (result is AccountSwitchRefused && result.reason != AccountSwitchRefusal.composerOpen) {
    appToast.showToastWarningMessage(
      context,
      AppLocalizations.of(context).delegatedMailboxUnavailable,
    );
    return;
  }
  showAccountSwitchFailureToast(context: context, appToast: appToast, args: args);
}

String _ownerDisplayName(ProviderContainer container, AccountId accountId) {
  final session = container.read(activeAccountProvider)?.session;
  final address = session?.accounts[accountId]?.name.value;
  if (session == null || address == null) return accountId.id.value;
  // Only a name already loaded: reading an unwatched autoDispose provider would send a query and drop it.
  final contactName = contactNameProvider(session, address);
  return (container.exists(contactName) ? container.read(contactName).value : null) ?? address;
}
