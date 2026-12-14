import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';

import 'intent_client_fakes.dart';

/// Counts who still waits on the stop: a Future cannot drop a listener.
class _CountingSignal extends DriveIntentCancelSignal {
  int listeners = 0;

  @override
  Future<void> get whenCancelled {
    listeners++;
    return super.whenCancelled;
  }
}

void main() {
  test('a finished run stops waiting on a stop shared by later runs', () async {
    final shared = _CountingSignal();
    for (var i = 0; i < 3; i++) {
      final host = FakeHost();
      final future = DriveIntentProtocol(now: () => DateTime.utc(2026)).run(DriveIntentRunRequest(
        intent: fakeIntent(),
        data: {'url': 'https://jmap.example/blob/$i'},
        host: host,
        resultTimeout: const Duration(seconds: 60),
        cancel: shared,
      ));
      await pumpEventQueue();
      send(host, message('ready'));
      await pumpEventQueue();
      send(host, message('done', extra: {'document': {'id': 'f$i'}}));
      await future;
    }

    // Each finished run, with its posted blob URL, stays reachable until the stop fires.
    expect(shared.listeners, 0);
  });
}
