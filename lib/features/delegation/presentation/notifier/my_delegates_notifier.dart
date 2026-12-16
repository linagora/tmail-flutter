import 'dart:async';

import 'package:delegation/model/delegate.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/get_delegates_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/update_delegate_send_as_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

part 'my_delegates_notifier.g.dart';

/// The people who can use my mailbox, listed in Settings › Delegation. See ADR-0115.
@riverpod
class MyDelegatesNotifier extends _$MyDelegatesNotifier with InteractorConsumer {
  int _latestLoadId = 0;
  Set<String> _lastUsernames = const {};

  /// The usernames of the last list shown, kept while a reload runs or after it failed.
  Set<String> get lastUsernames => _lastUsernames;

  @override
  AsyncValue<List<Delegate>> build() => const AsyncLoading();

  Future<void> load(Session session) async {
    final loadId = ++_latestLoadId;
    // A reload keeps the current list on screen instead of a spinner.
    if (!state.hasValue) state = const AsyncLoading();
    final interactor = ref.read(getDelegatesInteractorProvider);
    await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session).last,
      // A slow earlier read must not overwrite a newer list.
      isStale: () => !ref.mounted || loadId != _latestLoadId,
      onSuccess: (success) {
        if (success is GetDelegatesSuccess) _showList(success.delegates);
      },
      onFailure: (error, stackTrace) {
        // A failed reload keeps the list on screen: it was right when read, and only the first read has nothing to show.
        if (state.hasValue) return;
        state = AsyncError(error, stackTrace);
      },
    ));
  }

  /// Lets [delegate] send as me, or only on my behalf, then shows the list re-read with it.
  Future<bool> updateSendAs(Session session, Delegate delegate, bool sendAs) {
    final loadIdAtStart = _latestLoadId;
    final interactor = ref.read(updateDelegateSendAsInteractorProvider);
    return consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session, delegate, sendAs).last,
      isStale: () => !ref.mounted,
      onSuccess: (success) {
        if (success is! UpdateDelegateSendAsSuccess) return;
        final delegates = success.delegates;
        if (delegates != null && loadIdAtStart == _latestLoadId) return show(delegates);
        // The server took it, so the switch must not come back on the old value while a failed or outdated re-read is read again.
        _showSendAs(delegate.id, sendAs);
        unawaited(load(session));
      },
      onFailure: (_, __) {},
    ));
  }

  /// Shows a list read elsewhere, such as the one an add or remove request re-reads, and drops any older read in flight.
  void show(List<Delegate> delegates) {
    _latestLoadId++;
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
    _lastUsernames = delegates.map((delegate) => delegate.username).toSet();
    state = AsyncData(delegates);
  }
}
