import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

void main() {
  test('onCancel notifies early and late listeners synchronously and only once', () async {
    final signal = DriveIntentCancelSignal();
    final calls = <String>[];
    final cancelled = signal.whenCancelled;
    signal.onCancel(() => calls.add('early'));
    expect(calls, isEmpty);

    signal.cancel();
    expect(signal.isCancelled, isTrue);
    expect(calls, ['early']);

    signal.onCancel(() => calls.add('late'));
    expect(calls, ['early', 'late']);

    signal.cancel();
    await cancelled;
    expect(calls, ['early', 'late']);
  });
}
