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
import 'package:tmail_ui_user/features/delegation/presentation/delegation_ended_coordinator.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/session_reload.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_enabled_provider.dart';
import 'package:tmail_ui_user/features/home/domain/state/get_session_state.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/providers/active_ecosystem_provider.dart';
import 'package:tmail_ui_user/main/utils/current_time.dart';

part 'session_reload_notifier.g.dart';

final sessionReloadClockProvider = Provider<CurrentTime>((ref) => DateTime.now);

/// Re-reads the session, since the server pushes no session change. Holds the last applied re-read.
/// See ADR-0114 §Sync and §Revocation.
@Riverpod(keepAlive: true)
class SessionReloadNotifier extends _$SessionReloadNotifier with InteractorConsumer {
  static const resumeInterval = Duration(minutes: 1);
  static const accountNotFoundRetryInterval = Duration(seconds: 30);
  /// A request of the mailbox shown before a switch can still fail this long after it.
  static const accountSwitchSettleInterval = Duration(seconds: 30);

  GetSessionInteractor get _getSessionInteractor => Get.find<GetSessionInteractor>();

  Future<SessionReload?>? _inFlight;
  Future<SessionReload?>? _queued;
  _ReadRequesters? _queuedRequesters;
  DateTime? _lastResumeReadAt;
  DateTime? _accountNotFoundReadFailedAt;
  final _listedAfterAccountNotFound = <AccountId>{};
  int _resumeCount = 0;
  DateTime? _shownAccountChangedAt;

  /// Riverpod keeps this instance across rebuilds, so the fields of an ended session are reset here.
  @override
  SessionReload? build() {
    _inFlight = null;
    _queued = null;
    _queuedRequesters = null;
    _lastResumeReadAt = null;
    _accountNotFoundReadFailedAt = null;
    _listedAfterAccountNotFound.clear();
    _resumeCount = 0;
    _shownAccountChangedAt = null;
    ref.listen(activeAccountProvider.select((account) => account?.accountId), (_, _) {
      _shownAccountChangedAt = _now();
    });
    return null;
  }

  /// Starts after every change made before the call, so a removed mailbox is never listed again.
  /// [isOriginReplaced] skips a read every caller of which a newer call replaced or no longer needs.
  Future<Session?> reload({StaleGuard? isOriginReplaced}) async =>
      (await _readAfterCurrent(isOriginReplaced: isOriginReplaced))?.session;

  void reloadOnResume() {
    if (!ref.read(delegationEnabledProvider)) return;
    _resumeCount++;
    _listedAfterAccountNotFound.clear();
    _accountNotFoundReadFailedAt = null;
    if (_isWithin(resumeInterval, since: _lastResumeReadAt)) return;
    unawaited(_readAfterCurrent(servesResume: true));
  }

  /// Once a re-read still lists the shown account, its errors wait for the next resume. After a failed
  /// re-read, they wait [accountNotFoundRetryInterval].
  void reloadOnAccountNotFound() {
    final shownAccount = ref.read(activeAccountProvider);
    if (shownAccount == null || !shownAccount.isDelegated) return;
    if (!ref.read(delegationEnabledProvider)) return;
    final accountId = shownAccount.accountId;
    if (_waitsBeforeAccountNotFoundRead(accountId)) return;

    // A read started before a resume must not restore the suppression that resume cleared.
    var resumeCountAtReadStart = _resumeCount;
    // The error may come from the mailbox shown before, so the shown one is not held back on it.
    final mayComeFromPreviousAccount = _isWithin(accountSwitchSettleInterval, since: _shownAccountChangedAt);
    // A read of an ended session must not hold back the reads of the next one.
    final isStale = _staleGuardOfCurrentBuild();
    // A queued read is dropped when the read before it failed or still listed the account.
    unawaited(_readAfterCurrent(
      isOriginReplaced: () => _waitsBeforeAccountNotFoundRead(accountId),
      onStart: () => resumeCountAtReadStart = _resumeCount,
    ).then((reload) {
      if (isStale() || resumeCountAtReadStart != _resumeCount) return;
      // A queued read skipped by the guard above returns null without having failed.
      if (_waitsBeforeAccountNotFoundRead(accountId)) return;
      _recordAccountNotFoundRead(reload, accountId, holdsBackOnListing: !mayComeFromPreviousAccount);
    }));
  }

  void _recordAccountNotFoundRead(SessionReload? reload, AccountId accountId, {required bool holdsBackOnListing}) {
    _accountNotFoundReadFailedAt = reload == null ? _now() : null;
    if (!holdsBackOnListing) return;
    if (reload != null && reload.session.isDelegatedAccount(accountId)) {
      _listedAfterAccountNotFound.add(accountId);
    }
  }

  bool _waitsBeforeAccountNotFoundRead(AccountId accountId) =>
      _listedAfterAccountNotFound.contains(accountId) ||
      // Each failing call would otherwise start another read while the session endpoint is down.
      _isWithin(accountNotFoundRetryInterval, since: _accountNotFoundReadFailedAt);

  DateTime _now() => ref.read(sessionReloadClockProvider)();

  /// A clock moved back gives a negative difference, which counts as elapsed.
  bool _isWithin(Duration interval, {required DateTime? since}) {
    if (since == null) return false;
    final elapsed = _now().difference(since);
    return !elapsed.isNegative && elapsed < interval;
  }

  /// One read in flight. Calls made meanwhile share a single read that starts after it.
  Future<SessionReload?> _readAfterCurrent({
    StaleGuard? isOriginReplaced,
    bool servesResume = false,
    ReadStarted? onStart,
  }) {
    final inFlight = _inFlight;
    if (inFlight == null) {
      return _startRead(_ReadRequesters()..add(isOriginReplaced, servesResume: servesResume, onStart: onStart));
    }
    final requesters = _queuedRequesters ??= _ReadRequesters();
    requesters.add(isOriginReplaced, servesResume: servesResume, onStart: onStart);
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
    requesters.notifyStarted();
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
    final leave = leavesHere ? await ref.read(delegationEndedCoordinatorProvider).leave(shownAccount, isStale) : null;
    if (isStale()) return null;
    if (!ref.read(activeAccountProvider.notifier).applyReloadedSession(session)) return null;

    return state = SessionReload(
      session,
      revokedOwnerEmailAddress: revoked ? shownAccount.ownerEmailAddress : null,
      lostComposerCount: leave?.lostComposerCount ?? 0,
      couldNotReturnToMine: leave?.couldNotReturnToMine ?? false,
    );
  }

  bool _isShownDelegationRemoved(ActiveAccount shownAccount, Session session) {
    return shownAccount.isDelegated && !session.isDelegatedAccount(shownAccount.accountId);
  }
}

typedef ReadStarted = void Function();

/// The callers sharing one read. A caller without a guard is never replaced.
class _ReadRequesters {
  final _originGuards = <StaleGuard>[];
  final _onStartCallbacks = <ReadStarted>[];
  bool _hasUnguarded = false;
  bool servesResume = false;

  void add(StaleGuard? isOriginReplaced, {bool servesResume = false, ReadStarted? onStart}) {
    if (servesResume) this.servesResume = true;
    if (onStart != null) _onStartCallbacks.add(onStart);
    if (isOriginReplaced == null) {
      _hasUnguarded = true;
    } else {
      _originGuards.add(isOriginReplaced);
    }
  }

  void notifyStarted() {
    for (final onStart in _onStartCallbacks) {
      onStart();
    }
  }

  bool get allReplaced => !_hasUnguarded && _originGuards.every((isReplaced) => isReplaced());
}
