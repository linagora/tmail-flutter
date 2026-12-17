import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'delegate_send_as_changes_notifier.g.dart';

/// The delegates whose "Send as me" change is on its way: one change per delegate at a time.
@riverpod
class DelegateSendAsChangesNotifier extends _$DelegateSendAsChangesNotifier {
  @override
  Set<Id> build() => const {};

  /// Marks a change of [delegateId] as on its way, false when one already is.
  bool begin(Id delegateId) {
    if (state.contains(delegateId)) return false;
    state = {...state, delegateId};
    return true;
  }

  void end(Id delegateId) => state = {...state}..remove(delegateId);
}
