import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';

/// Known Drive results of one email's attachments.
class EmailDriveResults {
  /// By blob ID.
  final Map<String, BlobDriveResult> blobs;

  /// When the last LOOKUP answer for this email arrived.
  final DateTime? lookupAt;

  const EmailDriveResults({this.blobs = const {}, this.lookupAt});

  bool get hasNotConfirmed => blobs.values.any((r) => r is BlobNotConfirmedResult);
}
