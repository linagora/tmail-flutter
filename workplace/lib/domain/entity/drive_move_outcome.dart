import 'drive_stored_file.dart';

sealed class DriveMoveOutcome {
  const DriveMoveOutcome();
}

final class DriveMoveDone extends DriveMoveOutcome {
  final List<DriveStoredFile> files;

  const DriveMoveDone(this.files);
}

final class DriveMoveCancelled extends DriveMoveOutcome {
  const DriveMoveCancelled();
}

final class DriveMoveFailed extends DriveMoveOutcome {
  final Object error;

  const DriveMoveFailed(this.error);
}
