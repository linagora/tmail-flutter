bool isValidDriveClient(String? client) =>
    client != null && client.trim().isNotEmpty && client != '*';

/// Validates a browser- or WebView-stamped origin against the intent href.
class DriveOriginValidator {
  const DriveOriginValidator();

  bool isValid(String? origin, {required String intentOrigin}) =>
      origin != null && origin == intentOrigin;
}
