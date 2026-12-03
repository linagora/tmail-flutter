import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';

sealed class BlobAccessResult {
  const BlobAccessResult();
}

final class BlobAccessGranted extends BlobAccessResult {
  final Uri url;
  final DateTime? validUntil;

  const BlobAccessGranted(this.url, this.validUntil);

  @override
  String toString() => 'BlobAccessGranted([redacted])';
}

final class BlobAccessRefused extends BlobAccessResult {
  final BlobAccessDenied error;

  const BlobAccessRefused(this.error);
}
