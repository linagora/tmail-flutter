/// How one background Drive intent ended.
sealed class DriveIntentResult {
  const DriveIntentResult();
}

final class DriveIntentDone extends DriveIntentResult {
  final Object? document;
  final DateTime sentAt;

  const DriveIntentDone(this.document, this.sentAt);
}

final class DriveIntentErrored extends DriveIntentResult {
  final String? message;
  final int? status;

  /// When posting began; null when nothing was posted.
  final DateTime? sentAt;

  const DriveIntentErrored({this.message, this.status, this.sentAt});
}

final class DriveIntentCancelledByDrive extends DriveIntentResult {
  /// When posting began; null when nothing was posted.
  final DateTime? sentAt;

  const DriveIntentCancelledByDrive({this.sentAt});
}

final class DriveIntentPageFailed extends DriveIntentResult {
  final Object error;

  const DriveIntentPageFailed(this.error);
}

enum DriveIntentCut { timeout, rendererGone, stopped, pageFailed }

/// Cut before the data could reach Drive: nothing happened.
final class DriveIntentUnsent extends DriveIntentResult {
  final DriveIntentCut cut;

  const DriveIntentUnsent(this.cut);
}

/// Cut after the data was posted at [sentAt]: Drive may have acted.
final class DriveIntentUnanswered extends DriveIntentResult {
  final DriveIntentCut cut;
  final DateTime sentAt;

  const DriveIntentUnanswered(this.cut, this.sentAt);
}
