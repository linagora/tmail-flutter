import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';

void main() {
  final started = DateTime(2026, 12, 11, 10);
  final answered = started.add(const Duration(seconds: 2));

  Map<String, BlobDriveResult> apply(
    Map<String, BlobDriveResult> blobs,
    Map<String, String?> answer,
  ) =>
      LookupAnswerBatch(
        fileIdByBlobId: answer,
        startedAt: started,
        answeredAt: answered,
      ).applyTo(blobs);

  test('a no-file answer keeps a not confirmed result from before the LOOKUP', () {
    final notConfirmed = BlobNotConfirmedResult(started.subtract(const Duration(minutes: 1)));

    final next = apply({'b': notConfirmed}, {'b': null});

    expect(next['b'], same(notConfirmed));
  });

  test('a file answer replaces a not confirmed result', () {
    final next = apply(
      {'b': BlobNotConfirmedResult(started.subtract(const Duration(minutes: 1)))},
      {'b': 'file-1'},
    );

    expect(next['b'], isA<BlobFoundResult>());
  });

  test('a no-file answer clears a found result', () {
    final next = apply(
      {'b': BlobFoundResult('file-1', started.subtract(const Duration(minutes: 1)))},
      {'b': null},
    );

    expect(next, isEmpty);
  });
}
