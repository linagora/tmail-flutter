import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';

final _binding = TestWidgetsFlutterBinding.ensureInitialized();
final _changeState = _binding.handleAppLifecycleStateChanged;

void main() {
  _foregroundGateTests();
  _foregroundGateCancelTests();
  _backgroundWatchTests();
}

void _foregroundGateTests() {
  testWidgets('waitForForeground completes once visible and immediately when resumed', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    _changeState(AppLifecycleState.paused);
    var completed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => completed = true));
    await tester.pump();
    expect(completed, isFalse);

    _changeState(AppLifecycleState.hidden);
    await tester.pump();
    expect(completed, isFalse);

    _changeState(AppLifecycleState.inactive);
    await tester.pump();
    expect(completed, isTrue);
    _changeState(AppLifecycleState.resumed);

    var alreadyResumed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => alreadyResumed = true));
    await tester.pump();
    expect(alreadyResumed, isTrue);
  });

  testWidgets('waitForForeground completes at once when visible without focus', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    var completed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => completed = true));
    await tester.pump();
    expect(completed, isTrue);
    _changeState(AppLifecycleState.resumed);
  });

  testWidgets('waitForForeground keeps waiting while detached', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    _changeState(AppLifecycleState.paused);
    var completed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => completed = true));
    _changeState(AppLifecycleState.detached);
    await tester.pump();
    expect(completed, isFalse);

    // Detached goes straight to resumed.
    _changeState(AppLifecycleState.resumed);
    await tester.pump();
    expect(completed, isTrue);
  });

}

void _foregroundGateCancelTests() {
  testWidgets('waitForForeground completes and stops listening when cancelled', (tester) async {
    final disposed = _recordDisposals();
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    final cancel = Completer<void>();
    var completed = false;
    unawaited(waitForForeground(cancel.future).then((_) => completed = true));
    await tester.pump();
    expect(completed, isFalse);
    cancel.complete();
    await tester.pump();
    expect(completed, isTrue);
    expect(disposed.whereType<AppLifecycleListener>(), hasLength(1));
  });

  testWidgets('waitForForeground ignores a cancel that comes after the resume', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    final cancel = Completer<void>();
    var completions = 0;
    unawaited(waitForForeground(cancel.future).then((_) => completions++));

    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.resumed);
    await tester.pump();
    expect(completions, 1);

    cancel.complete();
    await tester.pump();
    expect(completions, 1);
    expect(tester.takeException(), isNull);
  });

}

/// The objects disposed from now until the test ends.
List<Object> _recordDisposals() {
  final disposed = <Object>[];
  void record(ObjectEvent event) {
    if (event is ObjectDisposed) disposed.add(event.object);
  }
  FlutterMemoryAllocations.instance.addListener(record);
  addTearDown(() => FlutterMemoryAllocations.instance.removeListener(record));
  return disposed;
}

void _backgroundWatchTests() {
  testWidgets('watchBackground started while hidden counts as backgrounded', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isTrue);
    watch.stop();
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.resumed);
  });

  testWidgets('watchBackground started while paused counts as backgrounded', (tester) async {
    _changeState(AppLifecycleState.resumed);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.hidden);
    _changeState(AppLifecycleState.paused);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isTrue);
    watch.stop();
    _changeState(AppLifecycleState.hidden);
    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.resumed);
  });

  testWidgets('watchBackground detects hiding and stops listening when disposed', (tester) async {
    _changeState(AppLifecycleState.resumed);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isFalse);
    _changeState(AppLifecycleState.inactive);
    expect(watch.wasBackgrounded(), isFalse);

    final stoppedWatch = watchBackground();
    stoppedWatch.stop();
    _changeState(AppLifecycleState.hidden);
    expect(watch.wasBackgrounded(), isTrue);
    expect(stoppedWatch.wasBackgrounded(), isFalse);

    _changeState(AppLifecycleState.inactive);
    _changeState(AppLifecycleState.resumed);
    expect(watch.wasBackgrounded(), isTrue);
    watch.stop();
    expect(tester.takeException(), isNull);
  });
}
