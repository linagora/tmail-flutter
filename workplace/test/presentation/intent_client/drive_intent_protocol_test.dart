import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/drive_intent_result.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';

import 'intent_client_fakes.dart';

void main() {
  late DriveIntentMessageRouter router;
  late FakeHost host;
  late DriveIntentCancelSignal cancel;
  final sentAt = DateTime.utc(2026);

  setUp(() {
    router = fakeRouter();
    host = FakeHost();
    cancel = DriveIntentCancelSignal();
  });

  Future<DriveIntentResult> run({Duration? resultTimeout = const Duration(seconds: 60)}) =>
      DriveIntentProtocol(router: router, now: () => sentAt).run(DriveIntentRunRequest(
        intent: fakeIntent(),
        data: {'k': 'v'},
        host: host,
        resultTimeout: resultTimeout,
        cancel: cancel,
      ));

  void expectClean() {
    expect(router.routeCount, 0);
    expect(host.closeCount, 1);
  }

  void expectUnanswered(DriveIntentResult? result, DriveIntentCut cut) {
    expect(result, isA<DriveIntentUnanswered>()
        .having((result) => result.cut, 'cut', cut)
        .having((result) => result.sentAt, 'sentAt', sentAt));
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
    expect(result.sentAt, sentAt);
    expectClean();
  });

  test('a data: intent URL does not throw while checking the origin', () async {
    final future = DriveIntentProtocol(router: router, now: () => sentAt).run(DriveIntentRunRequest(
      intent: WorkplaceIntent(intentId: 'i1', intentUrl: Uri.parse('data:text/html,x'), client: null),
      data: {'k': 'v'},
      host: host,
      resultTimeout: const Duration(seconds: 60),
      cancel: cancel,
    ));
    await pumpEventQueue();
    send(router, message('ready'), origin: '*');
    await pumpEventQueue();
    send(router, message('done', extra: {'document': 1}), origin: '*');

    expect(await future, isA<DriveIntentDone>());
    expect(host.posted, [{'k': 'v'}]);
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
    expect(first, isA<DriveIntentUnsent>()
        .having((result) => result.cut, 'cut', DriveIntentCut.timeout));

    host = FakeHost();
    DriveIntentResult? second;
    unawaited(run().then((value) => second = value));
    await tester.pump();
    send(router, message('ready'));
    await tester.pump(const Duration(seconds: 59));
    expect(second, isNull);
    await tester.pump(const Duration(seconds: 1));
    expectUnanswered(second, DriveIntentCut.timeout);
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
    expectUnanswered(result, DriveIntentCut.stopped);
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
    expectUnanswered(await future, DriveIntentCut.rendererGone);
    expectClean();
  });

  test('stops before ready and cleans up', () async {
    final future = run();
    await pumpEventQueue();
    cancel.cancel();
    expect(await future, isA<DriveIntentUnsent>()
        .having((result) => result.cut, 'cut', DriveIntentCut.stopped));
    expect(host.posted, isEmpty);
    expectClean();
  });

  test('stops after posting and cleans up', () async {
    final future = run();
    await pumpEventQueue();
    send(router, message('ready'));
    await pumpEventQueue();
    cancel.cancel();

    expectUnanswered(await future, DriveIntentCut.stopped);
    expectClean();
  });

  for (final (description, interrupt, cut) in [
    ('a stop', () => cancel.cancel(), DriveIntentCut.stopped),
    ('a lost renderer', () => host.onRendererGone!(), DriveIntentCut.rendererGone),
  ]) {
    test('$description while the data is being posted may have reached Drive', () async {
      final gate = Completer<void>();
      host.postGate = gate.future;
      final future = run();
      await pumpEventQueue();
      send(router, message('ready'));
      await pumpEventQueue();
      interrupt();
      expectUnanswered(await future, cut);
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
