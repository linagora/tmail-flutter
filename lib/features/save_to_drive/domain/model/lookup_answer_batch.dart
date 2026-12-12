import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';

/// One LOOKUP answer for an email: only answered blobs are in [fileIdByBlobId]
/// (null = no saved file). Blobs without an answer keep their state.
class LookupAnswerBatch {
  final Map<String, String?> fileIdByBlobId;
  final DateTime startedAt;
  final DateTime answeredAt;

  /// False when Drive left a blob out: the email then stays stale.
  final bool complete;

  /// Blobs saving now: the answer leaves them alone.
  final Set<String> savingBlobIds;

  const LookupAnswerBatch({
    required this.fileIdByBlobId,
    required this.startedAt,
    required this.answeredAt,
    this.complete = true,
    this.savingBlobIds = const {},
  });

  /// [blobs] after the answer. A blob that is saving, or got a result after
  /// the LOOKUP started, is left as it is.
  Map<String, BlobDriveResult> applyTo(Map<String, BlobDriveResult> blobs) {
    final next = {...blobs};
    for (final entry in fileIdByBlobId.entries) {
      final current = next[entry.key];
      if (_isLeftAlone(entry.key, current)) continue;
      final result = _resultOf(current, entry.value);
      if (result == null) {
        next.remove(entry.key);
      } else {
        next[entry.key] = result;
      }
    }
    return next;
  }

  bool _isLeftAlone(String blobId, BlobDriveResult? current) =>
      savingBlobIds.contains(blobId) ||
      (current != null && current.at.isAfter(startedAt));

  BlobDriveResult? _resultOf(BlobDriveResult? current, String? fileId) {
    if (fileId == null) {
      // Not confirmed: only its own recovery LOOKUP may clear it.
      return current is BlobSavedUnreferencedResult || current is BlobNotConfirmedResult
          ? current
          : null;
    }
    if (current is BlobSizeMismatchResult) return current;
    if (current is BlobSavedResult && current.file.fileId == fileId) return current;
    return BlobFoundResult(fileId, answeredAt);
  }
}
