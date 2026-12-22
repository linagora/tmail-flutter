import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_reader.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';

/// Reloads the folders once the network is back, after they failed to load offline.
mixin ReloadFoldersWhenOnlineMixin on ShownAccountStateConsumer {
  StreamSubscription<void>? _reloadFoldersWhenOnline;

  MailboxDashBoardController get mailboxDashBoardController;

  @override
  void onDone() {
    super.onDone();
    final failure = viewState.value.fold((failure) => failure, (_) => null);
    if (failure is GetAllMailboxFailure) _reloadFoldersOnceOnline(failure);
  }

  /// A manual Retry takes over: the folder stream can be listened to only once.
  @override
  VoidCallback retryActionOf(Stream<Either<Failure, Success>> retry) {
    final retryNow = super.retryActionOf(retry);
    return () {
      cancelReloadFoldersWhenOnline();
      retryNow();
    };
  }

  @override
  void onClose() {
    cancelReloadFoldersWhenOnline();
    super.onClose();
  }

  void cancelReloadFoldersWhenOnline() {
    _reloadFoldersWhenOnline?.cancel();
    _reloadFoldersWhenOnline = null;
  }

  void _reloadFoldersOnceOnline(GetAllMailboxFailure failure) {
    cancelReloadFoldersWhenOnline();
    final reload = failure.onRetry;
    if (failure.exception is! NoNetworkError || reload == null) return;
    // Built now, so the account guard stamps the account whose folders failed.
    final retry = retryActionOf(reload);
    final networkConnectionController = mailboxDashBoardController.networkConnectionController;
    final subscription = networkConnectionController.internetRestored.listen((_) => _reloadFolders(retry));
    _reloadFoldersWhenOnline = subscription;
    // The network may be back before the listener: its event is not replayed. A microtask runs after onDone shows the retry toast.
    scheduleMicrotask(() {
      if (identical(_reloadFoldersWhenOnline, subscription) &&
          networkConnectionController.isNetworkConnectionAvailable()) {
        _reloadFolders(retry);
      }
    });
  }

  void _reloadFolders(VoidCallback retry) {
    // The retry cancels the listener, so the folders reload once.
    // shortcut: ToastView keeps one toast, so this also closes any other toast shown since, track the toast id if that bites.
    ToastView.dismiss();
    retry();
  }
}
