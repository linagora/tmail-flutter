import 'drive_attachment_reference.dart';

/// One attachment Drive is asked to fetch from [url] and store.
class DriveUploadRequest {
  /// Short-lived, secret download URL: never logged.
  final Uri url;
  final String name;
  final DriveAttachmentReference reference;

  /// `Attachment.size`; lets a result with no reference still be checked.
  final int? expectedSize;

  const DriveUploadRequest({
    required this.url,
    required this.name,
    required this.reference,
    this.expectedSize,
  });

  @override
  String toString() => 'DriveUploadRequest(name: $name, reference: ${reference.id})';
}
