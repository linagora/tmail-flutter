import 'drive_stored_file.dart';

/// The save is known to have failed; nothing reached Drive.
enum DriveNotSavedReason {
  uploadError,
  cancelled,
  quotaExceeded,
  forbidden,
  unsupported,
  unreachable,
}

/// The save may or may not have happened; a later LOOKUP can tell.
enum DriveUnconfirmedReason {
  sizeMismatch,
  unverifiable,
  timeout,
  rendererGone,
  pageLoadFailed,
  malformed,
}

sealed class DriveUploadOutcome {
  const DriveUploadOutcome();
}

/// Drive confirmed the file; [referenced] says the attachment reference is on it.
final class DriveUploadSaved extends DriveUploadOutcome {
  final DriveStoredFile file;
  final bool referenced;

  const DriveUploadSaved(this.file, {required this.referenced});
}

final class DriveUploadUnconfirmed extends DriveUploadOutcome {
  final DriveUnconfirmedReason reason;
  final DriveStoredFile? file;

  /// When the UPLOAD data reached Drive; a recovery LOOKUP waits from here.
  final DateTime? dispatchedAt;

  const DriveUploadUnconfirmed(this.reason, {this.file, this.dispatchedAt});
}

final class DriveUploadNotSaved extends DriveUploadOutcome {
  final DriveNotSavedReason reason;
  final Object? error;

  const DriveUploadNotSaved(this.reason, {this.error});
}
