import 'package:core/utils/platform_info.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';

/// Keeps one save session alive while the same conversation view is shown.
/// Availability is checked by the chips, so a capability refresh never cuts a save.
/// The session follows the selected email, not the email widget, so collapsing
/// or remounting the body does not stop a save.
class DriveSaveConversationScope extends ConsumerStatefulWidget {
  const DriveSaveConversationScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DriveSaveConversationScope> createState() =>
      _DriveSaveConversationScopeState();
}

class _DriveSaveConversationScopeState
    extends ConsumerState<DriveSaveConversationScope> {
  late final Worker _worker;
  late final ProviderSubscription<Object?> _account;
  final _subscriptions = <ProviderSubscription<Object?>>[];
  DriveSaveScopeKey? _key;
  bool _syncPending = false;

  @override
  void initState() {
    super.initState();
    _worker = ever(Get.find<MailboxDashBoardController>().selectedEmail, (_) => _sync());
    _account = ref.listenManual(
      activeAccountProvider.select((account) => account?.accountId),
      (_, __) => _sync(),
    );
    _key = _keyOf();
    _open(_key);
  }

  /// The shown mailbox, which can be a delegated one: not the dashboard accountId.
  DriveSaveScopeKey? _keyOf() {
    if (PlatformInfo.isWeb) return null;
    final accountId = ref.read(activeAccountProvider)?.accountId;
    final emailId = Get.find<MailboxDashBoardController>().selectedEmail.value?.id;
    if (accountId == null || emailId == null) return null;
    return DriveSaveScopeKey(accountId: accountId, anchorId: emailId.id.value);
  }

  void _open(DriveSaveScopeKey? key) {
    if (key == null) return;
    _subscriptions
      ..add(ref.listenManual(driveSaveSessionProvider(key), (_, __) {}))
      ..add(ref.listenManual(driveLookupSessionProvider(key), (_, __) {}))
      ..add(ref.listenManual(driveLookupAskedProvider(key), (_, __) {}));
  }

  void _close() {
    for (final subscription in _subscriptions) {
      subscription.close();
    }
    _subscriptions.clear();
  }

  /// A change can arrive while a frame builds, where setState is not allowed:
  /// apply it once the frame ends, using the latest selection.
  void _sync() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      _apply();
    } else if (!_syncPending) {
      _syncPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncPending = false;
        if (mounted) _apply();
      });
    }
  }

  void _apply() {
    final next = _keyOf();
    if (next == _key) return;
    _close();
    _open(next);
    setState(() => _key = next);
  }

  @override
  void dispose() {
    _worker.dispose();
    _account.close();
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      DriveSaveScope(scopeKey: _key, child: widget.child);
}
