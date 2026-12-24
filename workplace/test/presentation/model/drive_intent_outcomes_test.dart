import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/message/workplace_intent_message.dart';
import 'package:workplace/presentation/model/drive_intent_outcomes.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';

void main() {
  group('DrivePickOutcomes', () {
    const outcomes = DrivePickOutcomes();

    WorkplaceIntentDoneMessage done(Object? document) =>
        WorkplaceIntentDoneMessage.fromJson({'document': document});

    test('maps a list of documents to the picked outcome', () {
      final outcome = outcomes.done(done([
        {'id': 'a', 'name': 'a.pdf', 'size': 1},
      ])) as DrivePickOutcomePicked;

      expect(outcome.documents.map((document) => document.id), ['a']);
    });

    test('maps a missing document to an empty pick', () {
      final outcome = outcomes.done(done(null)) as DrivePickOutcomePicked;

      expect(outcome.documents, isEmpty);
    });

    test('fails a document that is not a list and logs the reason', () {
      final recorder = _ErrorRecorder();
      AppLoggerRegistry.instance.registerHandler(recorder);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);

      final outcome = outcomes.done(done({'id': 'a'})) as DrivePickOutcomeFailed;

      expect(outcome.error, isA<FormatException>());
      expect(recorder.exceptions, [outcome.error]);
    });

    test('maps a failure and a cancel', () {
      final error = StateError('boom');

      expect(outcomes.failed(error), DrivePickOutcomeFailed(error));
      expect(outcomes.cancelled, const DrivePickOutcomeCancelled());
    });
  });

  group('DriveMoveOutcomes', () {
    final outcomes = DriveMoveOutcomes((document) => const DriveMoveDone([]));

    test('logs the reason a done result cannot be read', () {
      final recorder = _ErrorRecorder();
      AppLoggerRegistry.instance.registerHandler(recorder);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      const error = FormatException('no id');

      DriveMoveOutcomes((_) => const DriveMoveDoneUnreadable(error))
          .done(const WorkplaceIntentDoneMessage([]));

      expect(recorder.exceptions, [error]);
    });

    test('maps done through the MOVE parser', () {
      expect(
        outcomes.done(const WorkplaceIntentDoneMessage([])),
        isA<DriveMoveDone>(),
      );
    });

    test('maps a failure and a cancel', () {
      final error = StateError('boom');

      expect((outcomes.failed(error) as DriveMoveFailed).error, error);
      expect(outcomes.cancelled, isA<DriveMoveCancelled>());
    });
  });
}

class _ErrorRecorder extends LogHandler {
  final exceptions = <Object?>[];

  @override
  bool acceptsLevel(Level level) => level == Level.error;

  @override
  void handle(LogRecord record) => exceptions.add(record.exception);
}
