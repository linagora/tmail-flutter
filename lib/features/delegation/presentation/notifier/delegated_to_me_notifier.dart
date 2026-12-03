import 'package:delegation/model/delegated_account.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/get_delegated_accounts_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/session_reload_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';

part 'delegated_to_me_notifier.g.dart';

typedef OnSessionReloaded = void Function(Session session);

/// The mailboxes delegated to me, listed in Settings › Delegation. See ADR-0114.
@riverpod
class DelegatedToMeNotifier extends _$DelegatedToMeNotifier with InteractorConsumer {
  int _latestLoadId = 0;
  final _pendingRemovalIds = <Id>{};

  @override
  AsyncValue<List<DelegatedAccount>> build() => const AsyncLoading();

  /// With [onSessionReloaded], a list that no longer matches the session re-reads it, so the switcher follows
  /// a delegation granted or revoked while the app runs.
  Future<void> load(Session session, {OnSessionReloaded? onSessionReloaded}) async {
    final loadId = ++_latestLoadId;
    state = const AsyncLoading();
    final interactor = ref.read(getDelegatedAccountsInteractorProvider);
    final activeAccount = ref.read(activeAccountProvider.notifier);
    final sessionReload = ref.read(sessionReloadProvider.notifier);
    List<DelegatedAccount>? loaded;
    await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session).last,
      isStale: () => !ref.mounted || loadId != _latestLoadId,
      onSuccess: (success) {
        if (success is GetDelegatedAccountsSuccess) {
          loaded = success.delegatedAccounts;
          state = AsyncData(success.delegatedAccounts);
        }
      },
      onFailure: (error, stackTrace) => state = AsyncError(error, stackTrace),
    ));
    if (onSessionReloaded == null || _isLoadReplaced(loadId)) return;
    if (_sessionMissesChange(activeAccount, loaded)) {
      // A newer load compares the list with the session again, so this re-read must not overwrite its outcome.
      final reloadedSession = await sessionReload.reload(isOriginReplaced: () => _isLoadReplaced(loadId));
      if (reloadedSession != null && !_isLoadReplaced(loadId)) onSessionReloaded(reloadedSession);
    }
  }

  bool _isLoadReplaced(int loadId) => loadId != _latestLoadId;

  bool _sessionMissesChange(ActiveAccountNotifier activeAccount, List<DelegatedAccount>? accounts) {
    final session = activeAccount.currentSession;
    if (session == null || accounts == null) return false;
    final sessionOwners = session.delegatedAccounts.map((entry) => entry.value.name.value).toSet();
    return sessionOwners.length != accounts.length ||
        accounts.any((account) => !sessionOwners.contains(account.username));
  }

  /// Removes my access, then re-reads the session so the switcher drops that mailbox.
  Future<bool> remove(
    Session session,
    DelegatedAccount delegatedAccount, {
    OnSessionReloaded? onSessionReloaded,
  }) async {
    // A second tap while the first removal runs would fail on the server and show a false error.
    if (!_pendingRemovalIds.add(delegatedAccount.id)) return true;
    try {
      return await _removeAndReloadSession(session, delegatedAccount, onSessionReloaded);
    } finally {
      _pendingRemovalIds.remove(delegatedAccount.id);
    }
  }

  Future<bool> _removeAndReloadSession(
    Session session,
    DelegatedAccount delegatedAccount,
    OnSessionReloaded? onSessionReloaded,
  ) async {
    final interactor = ref.read(removeDelegatedAccountInteractorProvider);
    // Read before the await: the session must still reach the switcher if Settings closes meanwhile.
    final sessionReload = ref.read(sessionReloadProvider.notifier);
    final removed = await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session, delegatedAccount).last,
      isStale: () => false,
      onSuccess: (_) => _dropFromList(delegatedAccount),
      onFailure: (_, __) {},
    ));
    if (removed) {
      final reloadedSession = await sessionReload.reload();
      if (reloadedSession != null) onSessionReloaded?.call(reloadedSession);
    }
    return removed;
  }

  void _dropFromList(DelegatedAccount delegatedAccount) {
    if (!ref.mounted) return;
    final accounts = state.value;
    if (accounts == null) return;
    state = AsyncData(accounts.where((account) => account != delegatedAccount).toList());
  }
}
