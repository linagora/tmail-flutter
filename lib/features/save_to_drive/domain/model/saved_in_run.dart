import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

/// A file saved by the current queue run: the only files Organize may move.
class SavedInRun {
  final EmailResultsScope scope;
  final String blobId;
  final DriveStoredFile file;
  final bool unreferenced;

  const SavedInRun({
    required this.scope,
    required this.blobId,
    required this.file,
    required this.unreferenced,
  });

  /// Null for any outcome that is not a save.
  static SavedInRun? of(EmailResultsScope scope, String blobId, DriveUploadOutcome outcome) =>
      switch (outcome) {
        DriveUploadSaved(:final file) =>
          SavedInRun(scope: scope, blobId: blobId, file: file, unreferenced: false),
        DriveUploadSavedUnreferenced(:final file) =>
          SavedInRun(scope: scope, blobId: blobId, file: file, unreferenced: true),
        _ => null,
      };

  /// The upload outcome this file ended with.
  DriveUploadOutcome get outcome =>
      unreferenced ? DriveUploadSavedUnreferenced(file) : DriveUploadSaved(file);

  /// The stored result once MOVE reports the file's new place.
  BlobDriveResult movedTo(DriveStoredFile moved, DateTime at) =>
      unreferenced ? BlobSavedUnreferencedResult(moved, at) : BlobSavedResult(moved, at);
}
