import 'drive_stored_file.dart';

/// Why the save is known to have failed.
enum DriveNotSavedReason {
  uploadError,
  cancelled,
  quotaExceeded,
  forbidden,
  unsupported,
  unreachable,
  stopped,
  sizeMismatch,
}

/// The save may or may not have happened; a later LOOKUP can tell.
enum DriveUnconfirmedReason {
  unverifiable,
  timeout,
  rendererGone,
  malformed,
  stopped,

  /// Drive reported an error after the app left the foreground during the UPLOAD.
  backgrounded,
}

sealed class DriveUploadOutcome {
  const DriveUploadOutcome();
}

/// Drive confirmed a file with the attachment reference.
final class DriveUploadSaved extends DriveUploadOutcome {
  final DriveStoredFile file;

  const DriveUploadSaved(this.file);
}

/// The size confirms the file even though Drive returned no matching reference.
final class DriveUploadSavedUnreferenced extends DriveUploadOutcome {
  final DriveStoredFile file;

  const DriveUploadSavedUnreferenced(this.file);
}

final class DriveUploadUnconfirmed extends DriveUploadOutcome {
  final DriveUnconfirmedReason reason;
  final DriveStoredFile? file;

  /// When posting began, for timing the recovery LOOKUP.
  final DateTime? dispatchedAt;

  const DriveUploadUnconfirmed(this.reason, {this.file, this.dispatchedAt});
}

final class DriveUploadNotSaved extends DriveUploadOutcome {
  final DriveNotSavedReason reason;
  final Object? error;

  /// When posting began, set only for an error or cancel Drive sent after it.
  final DateTime? dispatchedAt;

  const DriveUploadNotSaved(this.reason, {this.error, this.dispatchedAt});
}
