class WorkplaceCreateIntentException implements Exception {}

class WorkplaceExchangeTokenException implements Exception {}

/// Drive answered an intent with `error`; [status] is its HTTP-like code
/// (413 = quota) when it sent one.
class DriveIntentErrorException implements Exception {
  final String? message;
  final int? status;

  DriveIntentErrorException({this.message, this.status});

  @override
  String toString() => 'DriveIntentErrorException: status=$status message=$message';
}

/// `POST /intents` named no Drive service: this stack cannot serve the intent.
class WorkplaceIntentUnsupportedException implements Exception {}

/// Drive refused the intent request twice (403), or the session cannot be
/// renewed because it runs under the bridge. A failed token exchange throws `WorkplaceTokenUnavailableException`.
class WorkplaceIntentForbiddenException implements Exception {}

/// No OIDC token, or Drive did not exchange it for an access token.
class WorkplaceTokenUnavailableException implements Exception {
  final String reason;

  WorkplaceTokenUnavailableException(this.reason);

  @override
  String toString() => 'WorkplaceTokenUnavailableException: $reason';
}

class DriveIntentPageLoadException implements Exception {
  final String reason;

  DriveIntentPageLoadException(this.reason);

  @override
  String toString() => 'DriveIntentPageLoadException: $reason';
}

class DriveIntentTimeoutException implements Exception {}

class WorkplaceNoIntentClientException implements Exception {}

/// The caller cancelled the Drive upload; no share link is returned.
class WorkplaceUploadCancelledException implements Exception {}

class DriveDownloadNullAttachmentException implements Exception {}

class DriveDownloadInsecureLinkException implements Exception {}

class DriveDownloadEmptyResponseException implements Exception {}

/// The response body ended before the declared `content-length` was reached,
/// so the staged file is a truncated copy of the document.
class DriveDownloadIncompleteException implements Exception {
  final int received;
  final int expected;

  DriveDownloadIncompleteException({
    required this.received,
    required this.expected,
  });

  @override
  String toString() =>
      'DriveDownloadIncompleteException: received $received of $expected bytes';
}
