import 'package:equatable/equatable.dart';

/// How a Drive intent modal ended; [DriveIntentOutcomeDone.document] is the
/// raw `done` payload, parsed by the caller for its own action.
sealed class DriveIntentOutcome extends Equatable {
  const DriveIntentOutcome();
}

final class DriveIntentOutcomeDone extends DriveIntentOutcome {
  final Object? document;
  const DriveIntentOutcomeDone(this.document);

  @override
  List<Object?> get props => [document];
}

final class DriveIntentOutcomeFailed extends DriveIntentOutcome {
  final Object error;
  const DriveIntentOutcomeFailed(this.error);

  @override
  List<Object> get props => [error];
}

final class DriveIntentOutcomeCancelled extends DriveIntentOutcome {
  const DriveIntentOutcomeCancelled();

  @override
  List<Object> get props => [];
}
