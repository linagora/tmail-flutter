import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/drive_intent_result.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';

import 'intent_client_fakes.dart';

void main() {
  late DriveIntentMessageRouter router;
  late FakeHost host;
  late DriveIntentCancelSignal cancel;
  late List<DateTime> dispatched;

  setUp(() {
    router = fakeRouter();
    host = FakeHost();
    cancel = DriveIntentCancelSignal();
    dispatched = [];
  });

  Future<DriveIntentResult> run({Duration? resultTimeout = const Duration(seconds: 60)}) =>
      DriveIntentProtocol(router: router).run(DriveIntentRunRequest(
        intent: fakeIntent(),
        data: {'k': 'v'},
        host: host,
        resultTimeout: resultTimeout,
        cancel: cancel,
        onDispatched: dispatched.add,
      ));

  void expectClean() {
    expect(router.routeCount, 0);
    expect(host.closeCount, 1);
  }

  test('posts the data once per ready and finishes on done', () async {
    final future = run();
    await pumpEventQueue();
    send(router, message('ready'));
    send(router, message('ready'));
    await pumpEventQueue();
    send(router, message('done', extra: {'document': {'id': 'f'}}));

    final result = await future as DriveIntentDone;
    expect(result.document, {'id': 'f'});
    expect(host.posted, [{'k': 'v'}]);
    expect(dispatched, hasLength(1));
    expectClean();
  });

  test('maps error and cancel messages', () async {
    var future = run();
    await pumpEventQueue();
    send(router, message('error', extra: {'error': {'message': 'm', 'status': 413}}));
    final errored = await future as DriveIntentErrored;
    expect((errored.message, errored.status), ('m', 413));

    host = FakeHost();
    future = run();
    await pumpEventQueue();
    send(router, message('cancel'));
    expect(await future, isA<DriveIntentCancelledByDrive>());
  });

  test('drops messages from a foreign origin and late messages', () async {
    final future = run();
    await pumpEventQueue();
    send(router, message('done'), origin: 'https://evil.example.com');
    send(router, message('cancel'));
    expect(await future, isA<DriveIntentCancelledByDrive>());
    send(router, message('done'));
    expectClean();
  });

  testWidgets('times out at 20 s without ready, then at 60 s after dispatch', (tester) async {
    DriveIntentResult? first;
    unawaited(run().then((value) => first = value));
    await tester.pump(const Duration(seconds: 20));
    expect((first as DriveIntentTimedOut).dispatched, isFalse);

    host = FakeHost();
    DriveIntentResult? second;
    unawaited(run().then((value) => second = value));
    await tester.pump();
    send(router, message('ready'));
    await tester.pump(const Duration(seconds: 59));
    expect(second, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect((second as DriveIntentTimedOut).dispatched, isTrue);
  });

  testWidgets('has no result deadline when resultTimeout is null', (tester) async {
    // Built inside the test zone, whose clock the pumps drive.
    cancel = DriveIntentCancelSignal();
    DriveIntentResult? result;
    unawaited(run(resultTimeout: null).then((value) => result = value));
    await tester.pump();
    send(router, message('ready'));
    await tester.pump(const Duration(hours: 2));
    expect(result, isNull);
    cancel.cancel();
    await tester.pump();
    expect((result as DriveIntentAborted).dispatched, isTrue);
  });

  test('a post failure is a page failure', () async {
    host.postError = StateError('x');
    final future = run();
    await pumpEventQueue();
    send(router, message('ready'));
    expect(await future, isA<DriveIntentPageFailed>());
    expectClean();
  });

  test('page failure counts only before dispatch; renderer loss always', () async {
    var future = run();
    await pumpEventQueue();
    host.onPageLoadFailed!(StateError('x'));
    expect(await future, isA<DriveIntentPageFailed>());

    host = FakeHost();
    future = run();
    await pumpEventQueue();
    send(router, message('ready'));
    await pumpEventQueue();
    host.onPageLoadFailed!(StateError('late'));
    host.onRendererGone!();
    expect((await future as DriveIntentRendererGone).dispatched, isTrue);
    expectClean();
  });

  test('cancel aborts with the dispatch state and cleans up', () async {
    final future = run();
    await pumpEventQueue();
    cancel.cancel();
    expect((await future as DriveIntentAborted).dispatched, isFalse);
    expectClean();
  });

  for (final (description, interrupt, isExpected) in <(String, void Function(), bool Function(DriveIntentResult))>[
    ('a cancel', () => cancel.cancel(), (r) => r is DriveIntentAborted && r.dispatched),
    ('a lost renderer', () => host.onRendererGone!(), (r) => r is DriveIntentRendererGone && r.dispatched),
  ]) {
    test('$description while the data is being posted may have reached Drive', () async {
      final gate = Completer<void>();
      host.postGate = gate.future;
      final future = run();
      await pumpEventQueue();
      send(router, message('ready'));
      await pumpEventQueue();
      interrupt();
      expect(isExpected(await future), isTrue);
      expect(dispatched, hasLength(1));
      gate.complete();
      expectClean();
    });
  }

  test('a duplicate intent id fails without leaving a route', () async {
    final first = run();
    await pumpEventQueue();
    expect(await run(), isA<DriveIntentPageFailed>());
    expect(router.routeCount, 1);
    cancel.cancel();
    await first;
  });
}
