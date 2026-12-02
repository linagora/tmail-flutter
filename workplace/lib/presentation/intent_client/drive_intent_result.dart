/// How one background Drive intent ended. `dispatched` says whether the intent
/// data had already reached Drive, i.e. whether the action may have happened.
sealed class DriveIntentResult {
  const DriveIntentResult();
}

final class DriveIntentDone extends DriveIntentResult {
  final Object? document;

  const DriveIntentDone(this.document);
}

final class DriveIntentErrored extends DriveIntentResult {
  final String? message;
  final int? status;

  const DriveIntentErrored({this.message, this.status});
}

final class DriveIntentCancelledByDrive extends DriveIntentResult {
  const DriveIntentCancelledByDrive();
}

final class DriveIntentTimedOut extends DriveIntentResult {
  final bool dispatched;

  const DriveIntentTimedOut({required this.dispatched});
}

final class DriveIntentPageFailed extends DriveIntentResult {
  final Object error;

  const DriveIntentPageFailed(this.error);
}

final class DriveIntentRendererGone extends DriveIntentResult {
  final bool dispatched;

  const DriveIntentRendererGone({required this.dispatched});
}

final class DriveIntentAborted extends DriveIntentResult {
  final bool dispatched;

  const DriveIntentAborted({required this.dispatched});
}
