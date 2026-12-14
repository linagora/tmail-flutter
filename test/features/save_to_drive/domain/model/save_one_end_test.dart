import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

void main() {
  group('SaveOneUploaded', () {
    test('takes its cause from the upload outcome', () {
      const end = SaveOneUploaded(DriveUploadNotSaved(DriveNotSavedReason.quotaExceeded));

      expect(end.cause, SaveToDriveFailureCause.driveFull);
      expect(end.marksUnsupported, isFalse);
    });

    test('has no cause for a saved file', () {
      const end = SaveOneUploaded(DriveUploadSaved(DriveStoredFile(fileId: 'file-1')));

      expect(end.cause, isNull);
    });

    test('marks the upload unsupported when Drive says so', () {
      const end = SaveOneUploaded(DriveUploadNotSaved(DriveNotSavedReason.unsupported));

      expect(end.marksUnsupported, isTrue);
      expect(end.cause, SaveToDriveFailureCause.unavailable);
    });

    test('fails when Drive cancels the headless upload', () {
      const end = SaveOneUploaded(DriveUploadNotSaved(DriveNotSavedReason.cancelled));

      expect(end.cause, SaveToDriveFailureCause.uploadFailed);
    });
  });

  test('SaveOneNotStarted carries its cause and unsupported flag', () {
    const end = SaveOneNotStarted(SaveToDriveFailureCause.unavailable, unsupported: true);

    expect(end.cause, SaveToDriveFailureCause.unavailable);
    expect(end.marksUnsupported, isTrue);
    expect(end.outcome, isNull);
    expect(const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess).marksUnsupported, isFalse);
  });

  test('SaveOneSilent shows no toast and writes no result', () {
    const end = SaveOneSilent();

    expect(end.cause, isNull);
    expect(end.outcome, isNull);
    expect(end.marksUnsupported, isFalse);
  });
}
