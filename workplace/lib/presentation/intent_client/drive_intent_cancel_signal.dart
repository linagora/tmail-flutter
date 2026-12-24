import 'dart:async';

/// Lets the caller abort a running intent; cancelling twice is harmless.
class DriveIntentCancelSignal {
  final Completer<void> _completer = Completer<void>();
  final Set<void Function()> _listeners = {};

  bool get isCancelled => _completer.isCompleted;

  Future<void> get whenCancelled => _completer.future;

  /// Runs [listener] on cancel, at once when the signal is already cancelled.
  /// Call the returned function to drop it once the run ends.
  void Function() onCancel(void Function() listener) {
    if (isCancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  void cancel() {
    if (_completer.isCompleted) return;
    _completer.complete();
    for (final listener in [..._listeners]) {
      listener();
    }
    _listeners.clear();
  }
}
