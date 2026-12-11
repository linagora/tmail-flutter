import '../../domain/entity/drive_attachment_reference.dart';
import '../../domain/entity/drive_upload_outcome.dart';
import '../../domain/entity/drive_upload_request.dart';
import 'drive_stored_file_parser.dart';

/// Turns the raw `done` document of an UPLOAD into what Mail can claim:
/// saved only when the reference or the size proves it is the right file.
DriveUploadOutcome classifyUploadDone(
  Object? document,
  DriveUploadRequest request,
  DateTime? dispatchedAt,
) {
  final file = parseStoredFile(document);
  if (file == null) return _malformed(dispatchedAt);
  final expected = request.expectedSize;
  // No size from Drive is no proof of a wrong file; a LOOKUP can tell later.
  if (expected != null && file.size == null) {
    return DriveUploadUnconfirmed(
      DriveUnconfirmedReason.unverifiable,
      file: file,
      dispatchedAt: dispatchedAt,
    );
  }
  if (expected != null && expected != file.size) {
    return const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch);
  }
  if (_isReferenced(document, request.reference.id)) {
    return DriveUploadSaved(file);
  }
  if (expected != null) return DriveUploadSavedUnreferenced(file);
  return DriveUploadUnconfirmed(
    DriveUnconfirmedReason.unverifiable,
    file: file,
    dispatchedAt: dispatchedAt,
  );
}

DriveUploadUnconfirmed _malformed(DateTime? dispatchedAt) => DriveUploadUnconfirmed(
      DriveUnconfirmedReason.malformed,
      dispatchedAt: dispatchedAt,
    );

bool _isReferenced(Object? document, String referenceId) {
  final relationships = document is Map ? document['relationships'] : null;
  final referencedBy = relationships is Map ? relationships['referenced_by'] : null;
  final data = referencedBy is Map ? referencedBy['data'] : null;
  return data is List &&
      data.any(
        (entry) =>
            entry is Map &&
            entry['type'] == DriveAttachmentReference.type &&
            entry['id'] == referenceId,
      );
}
