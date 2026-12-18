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

/// Drive answered done, but Mail cannot read which files moved.
final class DriveMoveDoneUnreadable extends DriveMoveOutcome {
  final Object error;

  const DriveMoveDoneUnreadable(this.error);
}

final class DriveMoveFailed extends DriveMoveOutcome {
  final Object error;

  const DriveMoveFailed(this.error);
}
