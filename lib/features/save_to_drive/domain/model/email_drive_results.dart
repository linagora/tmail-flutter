import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';

/// Known Drive results of one email's attachments.
class EmailDriveResults {
  /// By blob ID.
  final Map<String, BlobDriveResult> blobs;

  /// When the last LOOKUP answer for this email arrived.
  final DateTime? lookupAt;

  const EmailDriveResults({this.blobs = const {}, this.lookupAt});

  static const lookupFreshFor = Duration(seconds: 60);

  bool get hasNotConfirmed => blobs.values.any((r) => r is BlobNotConfirmedResult);

  bool get hasSaved => blobs.values.any((r) => r.showsSaved);

  bool isLookupFresh(DateTime now) {
    final at = lookupAt;
    return at != null && now.difference(at) < lookupFreshFor;
  }
}

/// Opening the email starts a LOOKUP: it is saved (keyword or a saved file known
/// here), LOOKUP is allowed, and the stored answer is stale. One rule for onOpen and the chip.
bool isLookupDueOnOpen({
  required bool hasKeyword,
  required EmailDriveResults? stored,
  required bool canLookup,
  required DateTime now,
}) =>
    canLookup &&
    (hasKeyword || (stored?.hasSaved ?? false)) &&
    !(stored?.isLookupFresh(now) ?? false);
