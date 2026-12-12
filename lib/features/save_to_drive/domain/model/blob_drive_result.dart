import 'package:workplace/domain/entity/drive_stored_file.dart';

/// What the app knows about an attachment after a save or a LOOKUP.
sealed class BlobDriveResult {
  final DateTime at;

  const BlobDriveResult(this.at);

  String? get fileId => switch (this) {
        BlobSavedResult(:final file) ||
        BlobSavedUnreferencedResult(:final file) =>
          file.fileId,
        BlobFoundResult(:final fileId) => fileId,
        BlobSizeMismatchResult() || BlobNotConfirmedResult() => null,
      };

  /// Saved, saved without a reference, or found by LOOKUP.
  bool get showsSaved => switch (this) {
        BlobSavedResult() ||
        BlobSavedUnreferencedResult() ||
        BlobFoundResult() =>
          true,
        BlobSizeMismatchResult() || BlobNotConfirmedResult() => false,
      };
}

final class BlobSavedResult extends BlobDriveResult {
  final DriveStoredFile file;

  const BlobSavedResult(this.file, super.at);
}

/// Saved, but Drive returned no matching reference (other devices cannot see it).
final class BlobSavedUnreferencedResult extends BlobDriveResult {
  final DriveStoredFile file;

  const BlobSavedUnreferencedResult(this.file, super.at);
}

/// A LOOKUP hit.
final class BlobFoundResult extends BlobDriveResult {
  @override
  final String fileId;

  const BlobFoundResult(this.fileId, super.at);
}

/// Drive kept a file of another size: the attachment stays idle.
final class BlobSizeMismatchResult extends BlobDriveResult {
  const BlobSizeMismatchResult(super.at);
}

/// The save may have happened; kept until a LOOKUP tells.
final class BlobNotConfirmedResult extends BlobDriveResult {
  final DateTime? dispatchedAt;

  const BlobNotConfirmedResult(super.at, {this.dispatchedAt});
}
