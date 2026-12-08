import 'dart:async';

import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/presentation/cleanup_ended_delegations.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/store_session_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/session_reload.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/session_reload_notifier.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/delegates/dashboard_provider_listener_delegate.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/controller/web_socket_controller.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

typedef ReenablePush = void Function();
typedef StoreSession = Future<void> Function(Session session);

/// Re-reads the session on resume and hands each re-read to the dashboard and Settings. See ADR-0114 §Sync.
class SessionReloadProviderListenerDelegate implements DashboardProviderListenerDelegate {
  final ReenablePush _reenablePush;
  final StoreSession _storeSession;
  ProviderSubscription<SessionReload?>? _subscription;
  AppLifecycleListener? _lifecycleListener;

  SessionReloadProviderListenerDelegate({ReenablePush? reenablePush, StoreSession? storeSession})
      : _reenablePush = reenablePush ?? (() => WebSocketController.instance.reenablePush()),
        _storeSession = storeSession ?? _storeWithInteractor;

  static Future<void> _storeWithInteractor(Session session) =>
      getBinding<StoreSessionInteractor>()?.execute(session).drain<void>() ?? Future.value();

  @override
  void setup(WidgetRef ref, BuildContext Function() contextOf) {
    final notifier = ref.read(sessionReloadProvider.notifier);
    _lifecycleListener = AppLifecycleListener(onResume: notifier.reloadOnResume);
    _subscription = ref.listenManual<SessionReload?>(sessionReloadProvider, (_, reload) {
      if (reload != null) _apply(reload, contextOf);
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
    _subscription?.close();
    _subscription = null;
  }

  void _apply(SessionReload reload, BuildContext Function() contextOf) {
    final dashboard = getBinding<MailboxDashBoardController>();
    if (dashboard == null) return;
    final previousSession = dashboard.sessionCurrent;
    dashboard.sessionCurrent = reload.session;
    getBinding<ManageAccountDashBoardController>()?.applyReloadedSession(reload.session);
    // An offline start reads the stored session, which would still list a revoked mailbox.
    if (PlatformInfo.isMobile) unawaited(_storeSession(reload.session));
    if (!_listsSameAccounts(previousSession, reload.session)) {
      _reenablePush();
    }
    if (reload.couldNotReturnToMine) {
      unawaited(_cleanupAndShowCouldNotReturnToMine(reload, contextOf));
      return;
    }
    unawaited(cleanupEndedDelegationsAndWarn(reload.session, fromCache: false, reload: reload));
  }

  bool _listsSameAccounts(Session? previous, Session next) {
    final previousIds = previous?.accounts.keys.toSet() ?? const {};
    final nextIds = next.accounts.keys.toSet();
    return previousIds.length == nextIds.length && previousIds.containsAll(nextIds);
  }

  /// The lost count goes into the error toast, since a separate lost-items warning would replace it.
  Future<void> _cleanupAndShowCouldNotReturnToMine(SessionReload reload, BuildContext Function() contextOf) async {
    // State.context throws once the dashboard is disposed, so read it before the await.
    final context = contextOf();
    final lost = reload.lostComposerCount + await cleanupEndedDelegations(reload.session, fromCache: false);
    final appToast = getBinding<AppToast>();
    if (appToast == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    appToast.showToastErrorMessage(
      context,
      [
        l10n.couldNotReturnToYourMailbox,
        if (lost > 0) l10n.endedDelegationLostItems(lost),
      ].join(' '),
    );
  }
}
