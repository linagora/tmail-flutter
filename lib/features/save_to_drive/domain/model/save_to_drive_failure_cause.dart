import 'package:workplace/domain/entity/drive_upload_outcome.dart';

/// Why a save did not end saved, one value per user-visible message.
enum SaveToDriveFailureCause {
  blobAccess,
  unreachable,
  uploadFailed,
  driveFull,
  denied,
  unavailable,
  notConfirmed,
}

/// Null when the save succeeded or the user stopped it in the app.
SaveToDriveFailureCause? causeOf(DriveUploadOutcome outcome) => switch (outcome) {
      DriveUploadSaved() || DriveUploadSavedUnreferenced() => null,
      DriveUploadUnconfirmed() => SaveToDriveFailureCause.notConfirmed,
      DriveUploadNotSaved(:final reason) => switch (reason) {
          DriveNotSavedReason.uploadError ||
          DriveNotSavedReason.sizeMismatch ||
          // The upload is headless, so a cancel from Drive is a failure the user never asked for.
          DriveNotSavedReason.cancelled =>
            SaveToDriveFailureCause.uploadFailed,
          DriveNotSavedReason.quotaExceeded => SaveToDriveFailureCause.driveFull,
          DriveNotSavedReason.forbidden => SaveToDriveFailureCause.denied,
          DriveNotSavedReason.unsupported => SaveToDriveFailureCause.unavailable,
          DriveNotSavedReason.unreachable => SaveToDriveFailureCause.unreachable,
          DriveNotSavedReason.stopped => null,
        },
    };
