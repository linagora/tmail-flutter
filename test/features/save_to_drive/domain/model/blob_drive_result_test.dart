import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';

void main() {
  final at = DateTime.utc(2026);
  final cases = <String, (BlobDriveResult, String?)>{
    'saved file': (
      BlobSavedResult(const DriveStoredFile(fileId: 'saved-id'), at),
      'saved-id',
    ),
    'saved file without a reference': (
      BlobSavedUnreferencedResult(const DriveStoredFile(fileId: 'unreferenced-id'), at),
      'unreferenced-id',
    ),
    'LOOKUP hit': (BlobFoundResult('found-id', at), 'found-id'),
    'size mismatch': (BlobSizeMismatchResult(at), null),
    'unconfirmed save': (BlobNotConfirmedResult(at), null),
  };

  for (final entry in cases.entries) {
    test('exposes the file ID for a ${entry.key} when known', () {
      final (result, fileId) = entry.value;
      expect(result.fileId, fileId);
    });
  }
}
