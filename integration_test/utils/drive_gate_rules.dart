/// Fault-gate rule specs for the Drive and JMAP requests Save to Drive makes.
/// `action` adds `status`, `hold`, `rewrite`, `times` (see drive_fault_gate.dart).
abstract final class DriveGateRules {
  static const _cozy = 'localtest.me';

  /// Creating the file `name` in Drive.
  static Map<String, Object?> fileCreate(String name, Map<String, Object?> action) => {
    'method': 'POST',
    'host': _cozy,
    'path': '/files/',
    'query': {'Type': 'file', 'Name': name},
    ...action,
  };

  /// Trading the OIDC token for a Drive token.
  static Map<String, Object?> tokenExchange(Map<String, Object?> action) => {
    'method': 'POST',
    'host': _cozy,
    'path': '/auth/token_exchange',
    ...action,
  };

  /// Creating the UPLOAD intent.
  static Map<String, Object?> uploadIntent(Map<String, Object?> action) => {
    'method': 'POST',
    'host': _cozy,
    'path': '/intents',
    'body': 'UPLOAD',
    ...action,
  };

  /// Creating the LOOKUP intent.
  static Map<String, Object?> lookupIntent(Map<String, Object?> action) => {
    'method': 'POST',
    'host': _cozy,
    'path': '/intents',
    'body': 'LOOKUP',
    ...action,
  };

  /// Creating the MOVE intent.
  static Map<String, Object?> moveIntent(Map<String, Object?> action) => {
    'method': 'POST',
    'host': _cozy,
    'path': '/intents',
    'body': 'MOVE',
    ...action,
  };

  /// Minting the blob URL Drive downloads the attachment from.
  static Map<String, Object?> blobUrlMint(Map<String, Object?> action) => {
    'method': 'POST',
    'host': 'jmap.',
    'path': '/jmap',
    'body': 'UnauthenticatedBlobAccess/set',
    ...action,
  };
}
