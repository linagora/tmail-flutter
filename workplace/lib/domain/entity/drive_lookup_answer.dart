sealed class DriveLookupAnswer {
  const DriveLookupAnswer();
}

/// Drive answered for [fileIdByRefId] (null = no saved file for that reference);
/// references in [unansweredRefIds] got no answer and stay unknown.
final class DriveLookupAnswered extends DriveLookupAnswer {
  final Map<String, String?> fileIdByRefId;
  final Set<String> unansweredRefIds;

  const DriveLookupAnswered(this.fileIdByRefId, this.unansweredRefIds);
}

/// This Drive has no LOOKUP intent.
final class DriveLookupUnsupported extends DriveLookupAnswer {
  const DriveLookupUnsupported();
}
