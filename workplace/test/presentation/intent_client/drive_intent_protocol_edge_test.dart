import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/drive_intent_result.dart';

import 'intent_client_fakes.dart';

void main() {
  late FakeHost host;
  late DriveIntentCancelSignal cancel;
  final sentAt = DateTime.utc(2026);

  setUp(() {
    host = FakeHost();
    cancel = DriveIntentCancelSignal();
  });

  Future<DriveIntentResult> run({Duration? resultTimeout = const Duration(seconds: 60)}) =>
      DriveIntentProtocol(now: () => sentAt).run(DriveIntentRunRequest(
        intent: fakeIntent(),
        data: {'k': 'v'},
        host: host,
        resultTimeout: resultTimeout,
        cancel: cancel,
      ));

  Matcher unanswered([DriveIntentCut? cut]) {
    var matcher = isA<DriveIntentUnanswered>().having((r) => r.sentAt, 'sentAt', sentAt);
    if (cut != null) matcher = matcher.having((r) => r.cut, 'cut', cut);
    return matcher;
  }

  group('data that may have reached Drive keeps its post time', () {
    test('a main-frame failure while the data is being posted', () async {
      final gate = Completer<void>();
      host.postGate = gate.future;
      final future = run();
      await pumpEventQueue();
      send(host, message('ready'));
      await pumpEventQueue();
      host.onPageLoadFailed!(StateError('main frame'));
      final result = await future;
      gate.complete();
      // Same as a stop or a lost renderer mid-post: Drive may have the data.
      expect(result, unanswered());
      expect(host.closeCount, 1);
    });

    test('a post that fails after it started', () async {
      host.onPost = (_) => throw StateError('post failed midway');
      final future = run();
      await pumpEventQueue();
      send(host, message('ready'));
      final result = await future;
      expect(host.posted, [{'k': 'v'}]);
      // The host does not promise that a rejected post never reached Drive.
      expect(result, unanswered());
      expect(host.closeCount, 1);
    });

    test('an open that fails after the data was posted', () async {
      final opened = Completer<void>();
      host.onOpen = () async {
        await opened.future;
        throw StateError('open failed');
      };
      final future = run();
      await pumpEventQueue();
      send(host, message('ready'));
      await pumpEventQueue();
      opened.complete();
      final result = await future;
      await pumpEventQueue();
      expect(host.posted, [{'k': 'v'}]);
      expect(result, unanswered(DriveIntentCut.pageFailed));
      expect(host.closeCount, 1);
    });

    test('a failure fired synchronously by open waits for the open to settle',
        () async {
      final settled = Completer<void>();
      host.onOpen = () {
        host.onPageLoadFailed!(StateError('sync'));
        return settled.future;
      };
      final result = await run();
      await pumpEventQueue();
      expect(result, isA<DriveIntentPageFailed>());
      expect(host.closeCount, 0);
      settled.complete();
      await pumpEventQueue();
      expect(host.closeCount, 1);
    });

    test('an open that fails before the data was posted', () async {
      host.onOpen = () async => throw StateError('open failed');
      final result = await run();
      await pumpEventQueue();
      expect(result, isA<DriveIntentPageFailed>());
      expect(host.posted, isEmpty);
      expect(host.closeCount, 1);
    });
  });

  group('the host is closed only after open has settled', () {
    Future<List<String>> interruptWhileOpening(
      Future<void> Function() interrupt,
      Future<void> Function() settleOpen,
    ) async {
      final events = <String>[];
      final opened = Completer<void>();
      host.onOpen = () async {
        await opened.future;
        events.add('open settled');
      };
      final observed = host;
      final closeSeen = Completer<void>();
      unawaited(run().then((_) async {
        await pumpEventQueue();
        if (observed.closeCount > 0) events.add('closed');
        closeSeen.complete();
      }));
      await interrupt();
      await closeSeen.future;
      opened.complete();
      await settleOpen();
      if (!events.contains('closed') && observed.closeCount > 0) events.add('closed');
      return events;
    }

    test('a stop during open', () async {
      final events = await interruptWhileOpening(
        () async {
          await pumpEventQueue();
          cancel.cancel();
        },
        pumpEventQueue,
      );
      expect(events, ['open settled', 'closed']);
    });

    testWidgets('the ready timeout during open', (tester) async {
      cancel = DriveIntentCancelSignal();
      final events = await interruptWhileOpening(
        () => tester.pump(const Duration(seconds: 20)),
        () => tester.pump(),
      );
      expect(events, ['open settled', 'closed']);
    });
  });

  group('done is a success only after the data was posted', () {
    test('an early done is ignored and the run goes on', () async {
      final future = run();
      await pumpEventQueue();
      send(host, message('done', extra: {'document': {'id': 'early'}}));
      await pumpEventQueue();
      send(host, message('ready'));
      await pumpEventQueue();
      send(host, message('done', extra: {'document': {'id': 'f'}}));

      final result = await future;
      expect(host.posted, [{'k': 'v'}]);
      expect(result, isA<DriveIntentDone>().having((r) => r.document, 'document', {'id': 'f'}));
    });

    test('a done while the data is being posted is accepted', () async {
      final gate = Completer<void>();
      host.postGate = gate.future;
      final future = run();
      await pumpEventQueue();
      send(host, message('ready'));
      await pumpEventQueue();
      send(host, message('done', extra: {'document': {'id': 'f'}}));
      final result = await future;
      gate.complete();
      expect(result, isA<DriveIntentDone>().having((r) => r.sentAt, 'sentAt', sentAt));
    });
  });

  test('a signal already cancelled stops the run without opening a page', () async {
    cancel.cancel();
    final result = await run();
    expect(result, isA<DriveIntentUnsent>().having((r) => r.cut, 'cut', DriveIntentCut.stopped));
    expect(host.onMessage, isNull, reason: 'host.open must not be called');
    expect(host.posted, isEmpty);
  });

  testWidgets('a ready just before the ready deadline gets the full result deadline', (tester) async {
    cancel = DriveIntentCancelSignal();
    // The post starts at 19.9 s and takes 0.2 s.
    host.onPost = (_) => host.postGate = Future<void>.delayed(const Duration(milliseconds: 200));
    DriveIntentResult? result;
    unawaited(run().then((value) => result = value));
    await tester.pump(const Duration(milliseconds: 19900));
    send(host, message('ready'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(result, isNull, reason: 'the 20 s ready deadline ended with ready');
    await tester.pump(const Duration(seconds: 59));
    expect(result, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(result, unanswered(DriveIntentCut.timeout));
  });

  testWidgets('with no result deadline, a main-frame failure after dispatch still ends the run',
      (tester) async {
    cancel = DriveIntentCancelSignal();
    DriveIntentResult? result;
    unawaited(run(resultTimeout: null).then((value) => result = value));
    await tester.pump();
    send(host, message('ready'));
    await tester.pump();
    host.onPageLoadFailed!(StateError('main frame'));
    await tester.pump(const Duration(hours: 2));
    // Nothing else would ever end it: no timer, and the page is gone.
    expect(result, unanswered());
    expect(host.closeCount, 1);
  });

  group('messages for another intent id are dropped', () {
    test('a terminal message does not end the run', () async {
      final future = run();
      await pumpEventQueue();
      send(host, message('done', id: 'other'));
      send(host, message('error', id: 'other'));
      send(host, message('cancel'));
      expect(await future, isA<DriveIntentCancelledByDrive>());
    });

    test('a ready does not post the data', () async {
      final future = run();
      await pumpEventQueue();
      send(host, message('ready', id: 'other'));
      await pumpEventQueue();
      expect(host.posted, isEmpty);
      cancel.cancel();
      expect(await future, isA<DriveIntentUnsent>());
    });
  });
}
