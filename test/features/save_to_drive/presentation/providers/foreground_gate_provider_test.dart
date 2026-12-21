import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final changeState = binding.handleAppLifecycleStateChanged;

  testWidgets('waitForForeground completes on resume and immediately when resumed', (tester) async {
    changeState(AppLifecycleState.resumed);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.paused);
    var completed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => completed = true));
    await tester.pump();
    expect(completed, isFalse);

    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.inactive);
    await tester.pump();
    expect(completed, isFalse);

    changeState(AppLifecycleState.resumed);
    await tester.pump();
    expect(completed, isTrue);

    var alreadyResumed = false;
    unawaited(waitForForeground(Completer<void>().future).then((_) => alreadyResumed = true));
    await tester.pump();
    expect(alreadyResumed, isTrue);
  });

  testWidgets('waitForForeground completes and stops listening when cancelled', (tester) async {
    changeState(AppLifecycleState.resumed);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    final cancel = Completer<void>();
    var completed = false;
    unawaited(waitForForeground(cancel.future).then((_) => completed = true));
    await tester.pump();
    expect(completed, isFalse);
    cancel.complete();
    await tester.pump();
    expect(completed, isTrue);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
    expect(tester.takeException(), isNull);
  });

  testWidgets('waitForForeground ignores a cancel that comes after the resume', (tester) async {
    changeState(AppLifecycleState.resumed);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    final cancel = Completer<void>();
    var completions = 0;
    unawaited(waitForForeground(cancel.future).then((_) => completions++));

    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
    await tester.pump();
    expect(completions, 1);

    cancel.complete();
    await tester.pump();
    expect(completions, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('watchBackground started while hidden counts as backgrounded', (tester) async {
    changeState(AppLifecycleState.resumed);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isTrue);
    watch.stop();
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
  });

  testWidgets('watchBackground started while paused counts as backgrounded', (tester) async {
    changeState(AppLifecycleState.resumed);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.paused);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isTrue);
    watch.stop();
    changeState(AppLifecycleState.hidden);
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
  });

  testWidgets('watchBackground detects hiding and stops listening when disposed', (tester) async {
    changeState(AppLifecycleState.resumed);
    final watch = watchBackground();
    expect(watch.wasBackgrounded(), isFalse);
    changeState(AppLifecycleState.inactive);
    expect(watch.wasBackgrounded(), isFalse);

    final stoppedWatch = watchBackground();
    stoppedWatch.stop();
    changeState(AppLifecycleState.hidden);
    expect(watch.wasBackgrounded(), isTrue);
    expect(stoppedWatch.wasBackgrounded(), isFalse);
    watch.stop();

    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
    expect(tester.takeException(), isNull);
  });
}
