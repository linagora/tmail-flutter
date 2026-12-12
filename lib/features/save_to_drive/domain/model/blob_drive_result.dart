import 'package:workplace/domain/entity/drive_stored_file.dart';

/// What the app knows about an attachment after a save.
sealed class BlobDriveResult {
  final DriveStoredFile file;
  final DateTime at;

  const BlobDriveResult(this.file, this.at);
}

final class BlobSavedResult extends BlobDriveResult {
  const BlobSavedResult(super.file, super.at);
}

/// Saved, but Drive returned no matching reference (other devices cannot see it).
final class BlobSavedUnreferencedResult extends BlobDriveResult {
  const BlobSavedUnreferencedResult(super.file, super.at);
}
