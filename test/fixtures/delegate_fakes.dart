import 'dart:async';

import 'package:delegation/model/delegate.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/remove_delegate_result.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/delegate_repository.dart';

/// Each read, add and remove stays pending until the test completes it, so in-flight states can be checked.
class FakeDelegateRepository implements DelegateRepository {
  final List<AccountId> getCalls = [];
  final List<Completer<List<Delegate>>> pendingGets = [];
  final List<Set<String>> addCalls = [];
  final List<bool> addSendAs = [];
  final List<Completer<AddDelegatesResult>> pendingAdds = [];
  final List<(AccountId, Delegate)> removeCalls = [];
  final List<Completer<RemoveDelegateResult>> pendingRemoves = [];
  final List<(AccountId, Delegate, bool)> updateSendAsCalls = [];
  final List<Completer<List<Delegate>?>> pendingSendAsUpdates = [];

  @override
  Future<List<Delegate>> getDelegates(AccountId accountId) {
    getCalls.add(accountId);
    final get = Completer<List<Delegate>>();
    pendingGets.add(get);
    return get.future;
  }

  @override
  Future<AddDelegatesResult> addDelegates(AccountId accountId, Set<String> usernames, {bool sendAs = true}) {
    addCalls.add(usernames);
    addSendAs.add(sendAs);
    final add = Completer<AddDelegatesResult>();
    pendingAdds.add(add);
    return add.future;
  }

  @override
  Future<RemoveDelegateResult> removeDelegate(AccountId accountId, Delegate delegate) {
    removeCalls.add((accountId, delegate));
    final remove = Completer<RemoveDelegateResult>();
    pendingRemoves.add(remove);
    return remove.future;
  }

  @override
  Future<List<Delegate>?> updateDelegateSendAs(AccountId accountId, Delegate delegate, bool sendAs) {
    updateSendAsCalls.add((accountId, delegate, sendAs));
    final update = Completer<List<Delegate>?>();
    pendingSendAsUpdates.add(update);
    return update.future;
  }
}
