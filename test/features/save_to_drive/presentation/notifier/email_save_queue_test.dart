import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/email_save_queue.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

void main() {
  test('counts outcomes and gives stop causes precedence until the user stops', () {
    final queue = EmailSaveQueue('account:email');
    const file = DriveStoredFile(fileId: 'file');
    const firstCause = SaveToDriveFailureCause.notConfirmed;
    const stopCause = SaveToDriveFailureCause.driveFull;

    expect(queue.summary.isEmpty, isTrue);
    queue.count(const DriveUploadSaved(file), null);
    queue.count(const DriveUploadSavedUnreferenced(file), null);
    queue.count(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.utc(2026)),
      firstCause,
    );
    queue.count(const DriveUploadNotSaved(DriveNotSavedReason.uploadError),
        SaveToDriveFailureCause.uploadFailed);
    queue.count(null, SaveToDriveFailureCause.blobAccess);

    const expected = SaveRunSummary(
      saved: 2, savedUnreferenced: 1, notSaved: 2, notConfirmed: 1,
      cause: firstCause, userStop: false, stopped: false,
    );
    expect(queue.summary, expected);
    expect(queue.summary.counted, 5);
    expect(queue.summary.isEmpty, isFalse);
    expect(queue.summary.hasFailure, isTrue);

    queue.stopCause = stopCause;
    expect(queue.summary.cause, stopCause);
    expect(queue.summary.stopped, isTrue);
    queue.userStop = true;
    expect(queue.summary, const SaveRunSummary(
      saved: 2, savedUnreferenced: 1, notSaved: 2, notConfirmed: 1,
      cause: null, userStop: true, stopped: true,
    ));
  });
}
