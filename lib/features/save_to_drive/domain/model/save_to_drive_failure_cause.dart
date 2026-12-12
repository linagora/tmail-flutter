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

/// Null when the save succeeded or the user stopped it.
SaveToDriveFailureCause? causeOf(DriveUploadOutcome outcome) => switch (outcome) {
      DriveUploadSaved() || DriveUploadSavedUnreferenced() => null,
      DriveUploadUnconfirmed() => SaveToDriveFailureCause.notConfirmed,
      DriveUploadNotSaved(:final reason) => switch (reason) {
          DriveNotSavedReason.uploadError ||
          DriveNotSavedReason.sizeMismatch =>
            SaveToDriveFailureCause.uploadFailed,
          DriveNotSavedReason.quotaExceeded => SaveToDriveFailureCause.driveFull,
          DriveNotSavedReason.forbidden => SaveToDriveFailureCause.denied,
          DriveNotSavedReason.unsupported => SaveToDriveFailureCause.unavailable,
          DriveNotSavedReason.unreachable => SaveToDriveFailureCause.unreachable,
          // Drive's cancel message: the user stopped it there.
          DriveNotSavedReason.stopped || DriveNotSavedReason.cancelled => null,
        },
    };
