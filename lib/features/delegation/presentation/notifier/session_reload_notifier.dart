import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/session_reload.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_enabled_provider.dart';
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/providers/active_ecosystem_provider.dart';
import 'package:tmail_ui_user/main/utils/current_time.dart';

part 'session_reload_notifier.g.dart';

typedef RevokedAccountLeave = ({int closedComposerCount, bool couldNotReturnToMine});

final sessionReloadClockProvider = Provider<CurrentTime>((ref) => DateTime.now);

/// Re-reads the session, since the server pushes no session change. Holds the last applied re-read.
/// See ADR-0114 §Sync and §Revocation.
@Riverpod(keepAlive: true)
class SessionReloadNotifier extends _$SessionReloadNotifier with InteractorConsumer {
  static const resumeInterval = Duration(minutes: 1);

  GetSessionInteractor get _getSessionInteractor => Get.find<GetSessionInteractor>();

  Future<SessionReload?>? _inFlight;
  Future<SessionReload?>? _queued;
  _ReadRequesters? _queuedRequesters;
  DateTime? _lastResumeReadAt;
  final _listedAfterAccountNotFound = <AccountId>{};
  int _resumeCount = 0;

  /// Riverpod keeps this instance across rebuilds, so the fields of an ended session are reset here.
  @override
  SessionReload? build() {
    _inFlight = null;
    _queued = null;
    _queuedRequesters = null;
    _lastResumeReadAt = null;
    _listedAfterAccountNotFound.clear();
    _resumeCount = 0;
    return null;
  }

  /// Starts after every change made before the call, so a removed mailbox is never listed again.
  /// [isOriginReplaced] skips applying a read every caller of which a newer call replaced.
  Future<Session?> reload({StaleGuard? isOriginReplaced}) async =>
      (await _readAfterCurrent(isOriginReplaced: isOriginReplaced))?.session;

  void reloadOnResume() {
    if (!ref.read(delegationEnabledProvider)) return;
    _resumeCount++;
    _listedAfterAccountNotFound.clear();
    final lastReadAt = _lastResumeReadAt;
    if (lastReadAt != null && _now().difference(lastReadAt) < resumeInterval) return;
    unawaited(_readAfterCurrent(servesResume: true));
  }

  /// Not throttled. Once a re-read still lists the shown account, its errors wait for the next resume.
  void reloadOnAccountNotFound() {
    final shownAccount = ref.read(activeAccountProvider);
    if (shownAccount == null || !shownAccount.isDelegated) return;
    if (!ref.read(delegationEnabledProvider)) return;
    final accountId = shownAccount.accountId;
    if (_listedAfterAccountNotFound.contains(accountId)) return;

    // A read answered after a resume must not restore the suppression that resume cleared.
    final resumeCountAtTrigger = _resumeCount;
    unawaited(_readAfterCurrent().then((reload) {
      if (resumeCountAtTrigger != _resumeCount) return;
      if (reload != null && reload.session.isDelegatedAccount(accountId)) {
        _listedAfterAccountNotFound.add(accountId);
      }
    }));
  }

  DateTime _now() => ref.read(sessionReloadClockProvider)();

  /// One read in flight. Calls made meanwhile share a single read that starts after it.
  Future<SessionReload?> _readAfterCurrent({StaleGuard? isOriginReplaced, bool servesResume = false}) {
    final inFlight = _inFlight;
    if (inFlight == null) {
      return _startRead(_ReadRequesters()..add(isOriginReplaced, servesResume: servesResume));
    }
    final requesters = _queuedRequesters ??= _ReadRequesters();
    requesters.add(isOriginReplaced, servesResume: servesResume);
    final isStale = _staleGuardOfCurrentBuild();
    return _queued ??= inFlight.then((_) {
      if (isStale()) return null;
      _queued = null;
      _queuedRequesters = null;
      if (requesters.allReplaced) return null;
      return _startRead(requesters);
    });
  }

  /// The resume interval counts from when a read starts, since a queued one can start much later.
  Future<SessionReload?> _startRead(_ReadRequesters requesters) {
    if (requesters.servesResume) _lastResumeReadAt = _now();
    late final Future<SessionReload?> read;
    read = _readAndApply(requesters).whenComplete(() {
      if (identical(_inFlight, read)) _inFlight = null;
    });
    return _inFlight = read;
  }

  Future<SessionReload?> _readAndApply(_ReadRequesters requesters) async {
    final isStale = _staleGuardOfCurrentBuild();
    Session? reloadedSession;
    try {
      await consumeInteractor(InteractorConsumeRequest(
        // The cache fallback would hide an expired login on mobile.
        run: () => _getSessionInteractor.execute(fallbackToCache: false).last,
        // A replaced read neither applies its session nor routes its failure.
        isStale: () => isStale() || requesters.allReplaced,
        onSuccess: (success) {
          // A cached session still lists a revoked mailbox.
          if (success is GetSessionSuccess && !success.fromCache) {
            reloadedSession = success.session;
          }
        },
        onFailure: (_, __) {},
        // A background re-read stays silent offline, an expired login still signs out.
        shouldRouteUrgentException: shouldRouteEcosystemUrgentException,
      ));
      final session = reloadedSession;
      if (session == null || isStale()) return null;
      // A read started before a newer call may be older than what that call already shows.
      if (requesters.allReplaced) return null;
      return await _apply(session, isStale);
    } catch (error, stackTrace) {
      // Callers are unawaited and a queued read waits on this one, so it never throws.
      logError(
        'SessionReloadNotifier::_readAndApply: ${error.runtimeType}',
        exception: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// [ref] moves to the next build, so a read started before a rebuild checks its own one.
  StaleGuard _staleGuardOfCurrentBuild() {
    final buildRef = ref;
    return () => !buildRef.mounted;
  }

  /// A late re-read never revives a signed-out or changed user.
  Future<SessionReload?> _apply(Session session, StaleGuard isStale) async {
    final shownAccount = ref.read(activeAccountProvider);
    if (shownAccount?.session.username != session.username) return null;

    final revoked = _isShownDelegationRemoved(shownAccount!, session);
    // A switch in flight cancels itself once the session drops its account, and falls back on its own.
    final leavesHere = revoked && !ref.read(accountSwitchProvider).isSwitching;
    final leave = leavesHere ? await _leaveRevokedAccount(shownAccount, isStale) : null;
    if (isStale()) return null;
    if (!ref.read(activeAccountProvider.notifier).applyReloadedSession(session)) return null;

    return state = SessionReload(
      session,
      revokedOwnerEmailAddress: revoked ? shownAccount.ownerEmailAddress : null,
      closedComposerCount: leave?.closedComposerCount ?? 0,
      couldNotReturnToMine: leave?.couldNotReturnToMine ?? false,
    );
  }

  bool _isShownDelegationRemoved(ActiveAccount shownAccount, Session session) {
    return shownAccount.isDelegated && !session.isDelegatedAccount(shownAccount.accountId);
  }

  /// A cancelled switch is not a failure: a newer switch replaced it.
  Future<RevokedAccountLeave?> _leaveRevokedAccount(ActiveAccount shownAccount, StaleGuard isStale) async {
    final view = ref.read(dashboardAccountSwitchViewProvider)();
    if (view == null) return null;
    try {
      final closedComposerCount = await view.closeComposers();
      // A sign-out during the close must not switch the account of the next login.
      if (isStale()) return null;
      // A mailbox picked by the user during the close wins over the return to their own one.
      if (ref.read(activeAccountProvider)?.accountId != shownAccount.accountId) {
        return (closedComposerCount: closedComposerCount, couldNotReturnToMine: false);
      }
      final result = await ref.read(accountSwitchProvider.notifier).switchTo(
        shownAccount.personalAccountId,
        view,
        closesOpenComposer: true,
      );
      return (
        closedComposerCount: closedComposerCount,
        couldNotReturnToMine: result is AccountSwitchFailed || result is AccountSwitchTimedOut,
      );
    } catch (error, stackTrace) {
      // The session is still applied, so the revoked account is dropped and only the error toast shows.
      logError(
        'SessionReloadNotifier::_leaveRevokedAccount: ${error.runtimeType}',
        exception: error,
        stackTrace: stackTrace,
      );
      return (closedComposerCount: 0, couldNotReturnToMine: true);
    }
  }
}

/// The callers sharing one read. A caller without a guard is never replaced.
class _ReadRequesters {
  final _originGuards = <StaleGuard>[];
  bool _hasUnguarded = false;
  bool servesResume = false;

  void add(StaleGuard? isOriginReplaced, {bool servesResume = false}) {
    if (servesResume) this.servesResume = true;
    if (isOriginReplaced == null) {
      _hasUnguarded = true;
    } else {
      _originGuards.add(isOriginReplaced);
    }
  }

  bool get allReplaced => !_hasUnguarded && _originGuards.every((isReplaced) => isReplaced());
}
