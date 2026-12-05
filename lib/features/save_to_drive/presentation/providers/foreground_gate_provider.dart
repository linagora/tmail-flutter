import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Completes once the app is in the foreground (at once when it already is) or [cancelled] completes.
typedef ForegroundGate = Future<void> Function(Future<void> cancelled);

final foregroundGateProvider = Provider<ForegroundGate>((ref) => waitForForeground);

Future<void> waitForForeground(Future<void> cancelled) {
  final state = _lifecycleState();
  if (state == null || state == AppLifecycleState.resumed) return Future.value();
  final done = Completer<void>();
  late final AppLifecycleListener listener;
  void finish() {
    if (done.isCompleted) return;
    listener.dispose();
    done.complete();
  }
  listener = AppLifecycleListener(onResume: finish);
  unawaited(cancelled.then((_) => finish()));
  return done.future;
}

/// Null when no widgets binding exists (plain unit tests): treated as foreground.
AppLifecycleState? _lifecycleState() {
  try {
    return WidgetsBinding.instance.lifecycleState;
  } catch (_) {
    return null;
  }
}

/// Tells whether the app left the foreground since the watch started.
typedef BackgroundWatch = ({bool Function() wasBackgrounded, void Function() stop});

final backgroundWatcherProvider = Provider<BackgroundWatch Function()>((ref) => watchBackground);

BackgroundWatch watchBackground() {
  // Started while hidden: the file already runs out of the foreground.
  final state = _lifecycleState();
  var backgrounded = state == AppLifecycleState.hidden || state == AppLifecycleState.paused;
  AppLifecycleListener? listener;
  try {
    listener = AppLifecycleListener(onHide: () => backgrounded = true);
  } catch (_) {
    // No widgets binding (plain unit tests): nothing to watch.
  }
  return (wasBackgrounded: () => backgrounded, stop: () => listener?.dispose());
}
