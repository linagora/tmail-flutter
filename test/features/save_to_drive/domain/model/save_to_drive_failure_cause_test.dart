import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

void main() {
  group('causeOf', () {
    const causes = {
      DriveNotSavedReason.uploadError: SaveToDriveFailureCause.uploadFailed,
      DriveNotSavedReason.cancelled: SaveToDriveFailureCause.uploadFailed,
      DriveNotSavedReason.sizeMismatch: SaveToDriveFailureCause.uploadFailed,
      DriveNotSavedReason.quotaExceeded: SaveToDriveFailureCause.driveFull,
      DriveNotSavedReason.forbidden: SaveToDriveFailureCause.denied,
      DriveNotSavedReason.unsupported: SaveToDriveFailureCause.unavailable,
      DriveNotSavedReason.unreachable: SaveToDriveFailureCause.unreachable,
      DriveNotSavedReason.stopped: null,
    };

    for (final entry in causes.entries) {
      test('maps ${entry.key.name} to ${entry.value?.name}', () {
        expect(causeOf(DriveUploadNotSaved(entry.key)), entry.value);
      });
    }

    const file = DriveStoredFile(fileId: 'file-1');

    test('maps an unconfirmed upload to notConfirmed', () {
      const outcome = DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout);

      expect(causeOf(outcome), SaveToDriveFailureCause.notConfirmed);
    });

    test('returns no cause for a saved file', () {
      expect(causeOf(const DriveUploadSaved(file)), isNull);
    });

    test('returns no cause for a saved unreferenced file', () {
      expect(causeOf(const DriveUploadSavedUnreferenced(file)), isNull);
    });
  });
}
