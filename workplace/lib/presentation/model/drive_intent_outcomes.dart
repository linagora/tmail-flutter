import 'package:core/utils/app_logger.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/message/workplace_intent_message.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';

typedef DriveMoveResultParser = DriveMoveOutcome Function(Object? document);

/// How one intent reports its ways of ending.
abstract interface class DriveIntentOutcomes {
  Object done(WorkplaceIntentDoneMessage message);
  Object failed(Object error);
  Object get cancelled;
}

final class DrivePickOutcomes implements DriveIntentOutcomes {
  const DrivePickOutcomes();

  @override
  DrivePickOutcome done(WorkplaceIntentDoneMessage message) {
    final document = message.document;
    if (document != null && document is! List) {
      const error = FormatException('PICK result is not a list');
      logError('driveIntent: drive page sent a malformed PICK result', exception: error);
      return const DrivePickOutcomeFailed(error);
    }
    log('driveIntent: done received, docs: ${message.documents.map((d) => '{id:${d.id}, name:${d.name}, size:${d.size}, mimeType:${d.mimeType}').join(', ')}');
    return DrivePickOutcomePicked(message.documents);
  }

  @override
  DrivePickOutcome failed(Object error) => DrivePickOutcomeFailed(error);

  @override
  DrivePickOutcome get cancelled => const DrivePickOutcomeCancelled();
}

final class DriveMoveOutcomes implements DriveIntentOutcomes {
  const DriveMoveOutcomes(this.parse);

  final DriveMoveResultParser parse;

  @override
  DriveMoveOutcome done(WorkplaceIntentDoneMessage message) {
    final outcome = parse(message.document);
    if (outcome is DriveMoveDoneUnreadable) {
      logError('driveIntent: drive page sent a malformed MOVE result', exception: outcome.error);
    }
    return outcome;
  }

  @override
  DriveMoveOutcome failed(Object error) => DriveMoveFailed(error);

  @override
  DriveMoveOutcome get cancelled => const DriveMoveCancelled();
}
