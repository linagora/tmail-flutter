class BlobAccessNotSupported implements Exception {
  const BlobAccessNotSupported();
}

class BlobAccessDenied implements Exception {
  final String? type;

  const BlobAccessDenied({this.type});
}

class BlobAccessTimeout implements Exception {
  const BlobAccessTimeout();
}
