import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';

/// Why the session ends before the server sign-out runs. A forced logout has no
/// preparation: it keeps what the same user needs after signing in again.
enum SessionEndTrigger { userSignOut, accountSwitch }

/// Teardown runs one stage after another; the handlers of one stage run together.
enum SessionTeardownStage {
  /// In-memory state of the session: shown account, user info, ecosystem.
  session,

  /// Reporting of the session, cleared before the data it could still describe.
  observability,

  /// Stored credentials, caches and browser storage of the account. They are
  /// cleared together, so one that never ends leaves no other on disk. A
  /// handler runs up to its first await when the stage starts, in registration
  /// order: the credentials handler drops the interceptors there, before any
  /// cache is touched.
  storage,

  /// Releases what the storage stage still used.
  close,
}

class SessionEndContext {
  const SessionEndContext({
    required this.trigger,
    this.session,
    this.accountId,
  });

  final SessionEndTrigger trigger;
  final Session? session;
  final AccountId? accountId;
}

/// Runs before the server sign-out, only for the triggers it declares.
abstract interface class SessionPrepareHandler {
  String get name;

  Set<SessionEndTrigger> get triggers;

  Future<void> onPrepare(SessionEndContext context);
}

/// Forgets the state its feature owns once the session ends, whatever ended it.
abstract interface class SessionTeardownHandler {
  String get name;

  SessionTeardownStage get stage;

  Future<void> onTeardown();
}
