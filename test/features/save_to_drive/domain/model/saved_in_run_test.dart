import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final scope = EmailResultsScope(
    accountId: DelegationFixtures.aliceAccountId,
    emailKey: 'alice:email-1',
    generation: 0,
  );
  const file = DriveStoredFile(fileId: 'file-1', dirId: 'dir-1');
  const moved = DriveStoredFile(fileId: 'file-1', dirId: 'dir-2', path: '/Docs/a.pdf');
  final at = DateTime(2026, 12, 4);

  group('SavedInRun.of', () {
    test('keeps a saved file as referenced', () {
      final item = SavedInRun.of(scope, 'blob-1', const DriveUploadSaved(file));

      expect(item?.file, file);
      expect(item?.blobId, 'blob-1');
      expect(item?.unreferenced, isFalse);
    });

    test('keeps a file saved without a reference as unreferenced', () {
      final item = SavedInRun.of(scope, 'blob-1', const DriveUploadSavedUnreferenced(file));

      expect(item?.unreferenced, isTrue);
    });

    test('is null for outcomes that saved nothing', () {
      expect(
        SavedInRun.of(scope, 'blob-1', const DriveUploadNotSaved(DriveNotSavedReason.quotaExceeded)),
        isNull,
      );
    });
  });

  group('SavedInRun.movedTo', () {
    test('keeps the referenced kind with the new file', () {
      final item = SavedInRun.of(scope, 'blob-1', const DriveUploadSaved(file))!;

      expect(item.movedTo(moved, at), isA<BlobSavedResult>().having((r) => r.file, 'file', moved));
    });

    test('keeps the unreferenced kind with the new file', () {
      final item = SavedInRun.of(scope, 'blob-1', const DriveUploadSavedUnreferenced(file))!;

      expect(
        item.movedTo(moved, at),
        isA<BlobSavedUnreferencedResult>().having((r) => r.file, 'file', moved),
      );
    });
  });
}
