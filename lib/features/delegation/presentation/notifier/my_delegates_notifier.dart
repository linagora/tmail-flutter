import 'dart:async';

import 'package:delegation/model/delegate.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/get_delegates_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/update_delegate_send_as_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/delegate_send_as_changes_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

part 'my_delegates_notifier.g.dart';

/// The people who can use my mailbox, listed in Settings › Delegation. See ADR-0115.
@riverpod
class MyDelegatesNotifier extends _$MyDelegatesNotifier with InteractorConsumer {
  int _latestLoadId = 0;
  int _shownListCount = 0;
  Set<String> _lastUsernames = const {};

  /// The account the last read was for, so a change of a signed-out account cannot publish into the next one.
  UserName? _listOwner;

  /// True from a read that must report its failure until a whole list is shown, so a kept list is never one the server may disagree with.
  bool _isRereadPending = false;

  /// The usernames of the last list shown, kept while a reload runs or after it failed.
  Set<String> get lastUsernames => _lastUsernames;

  /// Changes whenever a list is shown or a failed change may have reached the server, so a caller can tell whether its list is outdated.
  int get listVersion => _shownListCount;

  @override
  AsyncValue<List<Delegate>> build() {
    // Keeps the changes on their way alive as long as this list.
    ref.listen(delegateSendAsChangesProvider, (_, __) {});
    return const AsyncLoading();
  }

  /// Reads the list. A failure shows the error with Retry, unless [keepListOnFailure] keeps a list already on screen
  /// and no earlier read that had to report its failure is still unresolved.
  Future<void> load(Session session, {bool keepListOnFailure = false}) async {
    final loadId = ++_latestLoadId;
    _listOwner = session.username;
    // A newer read or shown list makes this read stale, so the pending flag cannot change before it ends.
    final keepsList = keepListOnFailure && !_isRereadPending;
    if (!keepsList) _isRereadPending = true;
    // A reload keeps the current list on screen instead of a spinner.
    if (!state.hasValue) state = const AsyncLoading();
    final interactor = ref.read(getDelegatesInteractorProvider);
    await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session).last,
      // A slow earlier read must not overwrite a newer list.
      isStale: () => !ref.mounted || loadId != _latestLoadId,
      onSuccess: (success) {
        if (success is GetDelegatesSuccess) _showWholeList(success.delegates);
      },
      onFailure: (error, stackTrace) {
        if (keepsList && state.hasValue) return;
        state = AsyncError(error, stackTrace);
      },
    ));
  }

  /// Lets [delegate] send as me, or only on my behalf, then shows the list re-read with it.
  /// Null when a change of [delegate] is already on its way.
  Future<bool?> updateSendAs(Session session, Delegate delegate, bool sendAs) async {
    final changes = ref.read(delegateSendAsChangesProvider.notifier);
    if (!changes.begin(delegate.id)) return null;
    // Leaving the tab must not drop the reply, or the tab opened again may show the value from before the change.
    final keepAlive = ref.keepAlive();
    final loadIdAtStart = _latestLoadId;
    final interactor = ref.read(updateDelegateSendAsInteractorProvider);
    final isChanged = await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session, delegate, sendAs).last,
      isStale: () => !ref.mounted || _isListOfAnotherAccount(session),
      onSuccess: (success) {
        if (success is! UpdateDelegateSendAsSuccess) return;
        final delegates = success.delegates;
        if (delegates != null && loadIdAtStart == _latestLoadId) return show(delegates);
        // The server took it, so the switch must not come back on the old value while a failed or outdated re-read is read again.
        _showSendAs(delegate.id, sendAs);
        unawaited(load(session, keepListOnFailure: true));
      },
      // The server may have stored the change before its reply was lost, so the switch shows what it read.
      onFailure: (_, __) {
        // Outdates a re-read taken before the change, like a list shown would.
        _shownListCount++;
        unawaited(load(session));
      },
    ));
    if (ref.mounted) changes.end(delegate.id);
    keepAlive.close();
    return isChanged;
  }

  /// Shows the list an add or remove request re-read. Reads it again when there is none, or when a newer list was shown
  /// since [listVersion], so an older snapshot never hides a change made meanwhile.
  void showReread(Session session, List<Delegate>? delegates, {required int listVersion}) {
    if (delegates == null || listVersion != _shownListCount) {
      unawaited(load(session));
      return;
    }
    show(delegates);
  }

  /// Shows a list read elsewhere and drops any older read in flight.
  void show(List<Delegate> delegates) {
    _latestLoadId++;
    _showWholeList(delegates);
  }

  bool _isListOfAnotherAccount(Session session) => _listOwner != null && _listOwner != session.username;

  void _showWholeList(List<Delegate> delegates) {
    _isRereadPending = false;
    _showList(delegates);
  }

  void _showSendAs(Id delegateId, bool sendAs) {
    final delegates = state.value;
    if (delegates == null) return;
    _showList([
      for (final delegate in delegates)
        delegate.id == delegateId ? Delegate(id: delegate.id, username: delegate.username, sendAs: sendAs) : delegate,
    ]);
  }

  void _showList(List<Delegate> delegates) {
    _shownListCount++;
    _lastUsernames = delegates.map((delegate) => delegate.username).toSet();
    state = AsyncData(delegates);
  }
}
