import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';

/// Opens the cached default mailbox when a folder load fails, so its emails show instead of a spinner.
///
/// Retry then selects the same mailbox again, which does not reload its emails: the next
/// successful folder load reloads them once.
class FallbackMailboxEmailReload {
  FallbackMailboxEmailReload(this._dashboardController);

  final MailboxDashBoardController _dashboardController;
  bool _isPending = false;

  void selectFallbackMailbox(void Function() selectDefaultMailbox) {
    if (_dashboardController.selectedMailbox.value != null) return;
    selectDefaultMailbox();
    _isPending = _dashboardController.selectedMailbox.value != null;
  }

  void reloadEmailsIfPending() {
    if (!_isPending) return;
    _isPending = false;
    _dashboardController.dispatchEmailUIAction(RefreshAllEmailAction());
  }
}
