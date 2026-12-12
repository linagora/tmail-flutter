/// Describes why Drive did not answer a reference.
enum DriveLookupGap { timeout, failed, stopped, rejected }

sealed class DriveLookupAnswer {
  const DriveLookupAnswer();
}

final class DriveLookupAnswered extends DriveLookupAnswer {
  final Map<String, String?> fileIdByRefId; // null = no saved file
  final Map<String, DriveLookupGap> unanswered;

  const DriveLookupAnswered(this.fileIdByRefId, this.unanswered);
}

final class DriveLookupUnsupported extends DriveLookupAnswer {
  const DriveLookupUnsupported();
}
