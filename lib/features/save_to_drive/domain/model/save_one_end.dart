import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

/// How one save ended; [cause] picks the toast and null shows none.
sealed class SaveOneEnd {
  const SaveOneEnd();

  SaveToDriveFailureCause? get cause;

  DriveUploadOutcome? get outcome => null;

  bool get marksUnsupported => false;

  /// The Drive page itself refused the intent, so no LOOKUP can work either.
  bool get marksDriveMissing => false;
}

/// The upload ran and Drive, or the page, answered.
final class SaveOneUploaded extends SaveOneEnd {
  const SaveOneUploaded(this.outcome);

  @override
  final DriveUploadOutcome outcome;

  @override
  SaveToDriveFailureCause? get cause => causeOf(outcome);

  @override
  bool get marksUnsupported => marksDriveMissing;

  @override
  bool get marksDriveMissing => switch (outcome) {
        DriveUploadNotSaved(:final reason) => reason == DriveNotSavedReason.unsupported,
        _ => false,
      };
}

/// The save ended before any upload was sent.
final class SaveOneNotStarted extends SaveOneEnd {
  const SaveOneNotStarted(this.cause, {this.unsupported = false});

  @override
  final SaveToDriveFailureCause cause;

  final bool unsupported;

  @override
  bool get marksUnsupported => unsupported;
}

/// Left the view, or an urgent error took over: no toast.
final class SaveOneSilent extends SaveOneEnd {
  const SaveOneSilent();

  @override
  SaveToDriveFailureCause? get cause => null;
}
