import 'dart:async';

import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';

/// The owner's send rule for one composer writing from a delegated [mailbox], copied from Riverpod so the requests
/// built outside the widget tree can read it.
class DelegatedSendModeTracker {
  // Long enough for a slow mobile network to answer DelegatedAccount/get, short enough that Send does not look stuck.
  static const _readWait = Duration(seconds: 10);

  final ActiveAccount mailbox;
  Completer<void> _read = Completer<void>();
  DelegatedSendMode? _mode;

  DelegatedSendModeTracker(this.mailbox);

  DelegatedSendMode? get mode => _mode;

  void apply(DelegatedSendMode mode) {
    _mode = mode;
    if (mode.isPending) {
      // A retried rule is unsettled again: the next Send waits for this read, not for the earlier one.
      if (_read.isCompleted) _read = Completer<void>();
      return;
    }
    if (!_read.isCompleted) _read.complete();
  }

  // A send never goes out as the owner while the owner may have ruled it out, and a read that never ends counts as failed.
  Future<void> waitForRead() async {
    if (_mode?.isPending == false) return;
    await _read.future.timeout(_readWait, onTimeout: () {});
    final mode = _mode;
    if (mode != null && !mode.isPending) return;
    _mode = mode?.onBehalfOnly ??
        DelegatedSendMode(
          right: DelegateSendRight.onBehalfOnly,
          isOnBehalfChosen: false,
          writer: EmailAddress(null, mailbox.writerEmailAddress),
        );
  }
}
