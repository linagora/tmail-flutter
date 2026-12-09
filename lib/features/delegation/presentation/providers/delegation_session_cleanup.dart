import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/session_reload_notifier.dart';

/// Ends the account-switch session of [container].
///
/// The container comes from `SessionEndBindings`, so a logout ends the session
/// even when no widget context is available.
void endDelegationSession(ProviderContainer container) {
  container.read(accountSwitchProvider.notifier).endSession();
  // The next user starts unthrottled, and a re-read still in flight is dropped.
  container.invalidate(sessionReloadProvider);
}
