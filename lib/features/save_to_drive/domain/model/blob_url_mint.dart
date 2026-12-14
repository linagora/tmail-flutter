import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';

/// How minting one blob URL ended, the known refusals included.
sealed class BlobUrlMint {
  const BlobUrlMint();
}

final class BlobUrlMinted extends BlobUrlMint {
  const BlobUrlMinted(this.url);

  final Uri url;

  @override
  String toString() => 'BlobUrlMinted([redacted])';
}

final class BlobUrlRefused extends BlobUrlMint {
  const BlobUrlRefused(this.reason);

  final BlobAccessDenied reason;
}

final class BlobUrlNotSupported extends BlobUrlMint {
  const BlobUrlNotSupported();
}

final class BlobUrlTimedOut extends BlobUrlMint {
  const BlobUrlTimedOut();
}
