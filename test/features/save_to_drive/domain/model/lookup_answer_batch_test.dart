import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';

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

  // Organize writes the moved file with the time of the move.
  const moved = DriveStoredFile(fileId: 'file-1', dirId: 'new-dir', path: '/Docs/a.pdf');

  test('a LOOKUP that started before a move leaves the moved file alone', () {
    final afterMove = BlobSavedResult(moved, started.add(const Duration(seconds: 1)));

    for (final answer in <String?>[null, 'file-1', 'file-2']) {
      expect(apply({'b': afterMove}, {'b': answer})['b'], same(afterMove), reason: 'answer $answer');
    }
  });

  test('a later LOOKUP that finds the moved file keeps its new place', () {
    final beforeLookup = BlobSavedResult(moved, started.subtract(const Duration(minutes: 1)));

    expect(apply({'b': beforeLookup}, {'b': 'file-1'})['b'], same(beforeLookup));
  });

  test('a later LOOKUP keeps a moved file saved without a reference', () {
    final beforeLookup = BlobSavedUnreferencedResult(moved, started.subtract(const Duration(minutes: 1)));

    expect(apply({'b': beforeLookup}, {'b': null})['b'], same(beforeLookup));
  });
}
