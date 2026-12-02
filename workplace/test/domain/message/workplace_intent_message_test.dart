import 'dart:convert';

import 'package:workplace/domain/message/workplace_intent_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const intentId = 'abc123';

  String encode(Map<String, dynamic> map) => jsonEncode(map);

  group('parseWorkplaceIntentMessage', () {
    test('ready type returns WorkplaceIntentReadyMessage', () {
      final raw = encode({'type': 'intent-$intentId:ready'});
      expect(
        WorkplaceIntentMessage.parse(intentId, raw),
        isA<WorkplaceIntentReadyMessage>(),
      );
    });

    test('readyToUse type returns WorkplaceIntentReadyToUseMessage', () {
      final raw = encode({'type': 'intent-$intentId:readyToUse'});
      expect(
        WorkplaceIntentMessage.parse(intentId, raw),
        isA<WorkplaceIntentReadyToUseMessage>(),
      );
    });

    test('error type returns WorkplaceIntentErrorMessage', () {
      final raw = encode({'type': 'intent-$intentId:error'});
      expect(
        WorkplaceIntentMessage.parse(intentId, raw),
        isA<WorkplaceIntentErrorMessage>(),
      );
    });

    test('cancel type returns WorkplaceIntentCancelMessage', () {
      final raw = encode({'type': 'intent-$intentId:cancel'});
      expect(
        WorkplaceIntentMessage.parse(intentId, raw),
        isA<WorkplaceIntentCancelMessage>(),
      );
    });

    group('done type', () {
      for (final document in <Object?>[null, 1, {'id': 'doc1'}, ['raw']]) {
        test('keeps raw document payload $document', () {
          final raw = encode({'type': 'intent-$intentId:done', 'document': document});
          final msg = parseWorkplaceIntentMessage(intentId, raw) as WorkplaceIntentDoneMessage;
          expect(msg.document, document);
        });
      }

      test('returns a null document when its key is absent', () {
        final raw = encode({'type': 'intent-$intentId:done'});
        final msg = parseWorkplaceIntentMessage(intentId, raw) as WorkplaceIntentDoneMessage;
        expect(msg.document, isNull);
      });
    });

    group('error payload', () {
      for (final (error, message, status) in [
        ('Denied', 'Denied', null),
        ({'message': 'Denied', 'status': 403}, 'Denied', 403),
        ({'message': 'Denied', 'status': '403'}, 'Denied', 403),
        ({'message': 1, 'status': 'invalid'}, null, null),
        (null, null, null),
      ]) {
        test('parses $error', () {
          final raw = encode({'type': 'intent-$intentId:error', 'error': error});
          final msg = parseWorkplaceIntentMessage(intentId, raw) as WorkplaceIntentErrorMessage;
          expect(msg.message, message);
          expect(msg.status, status);
        });
      }
    });

    test('rejects non-object JSON', () {
      for (final raw in ['[]', 'null', '1', '"message"']) {
        expect(() => parseWorkplaceIntentMessage(intentId, raw), throwsFormatException);
      }
    });

    group('unknown type', () {
      test('unrecognised type string returns WorkplaceIntentUnknownMessage', () {
        final raw = encode({'type': 'some-other-event'});
        final msg = WorkplaceIntentMessage.parse(intentId, raw);
        expect(msg, isA<WorkplaceIntentUnknownMessage>());
        expect((msg as WorkplaceIntentUnknownMessage).type, 'some-other-event');
      });

      test('missing type field defaults to empty string → WorkplaceIntentUnknownMessage', () {
        final raw = encode(<String, dynamic>{});
        final msg = WorkplaceIntentMessage.parse(intentId, raw);
        expect(msg, isA<WorkplaceIntentUnknownMessage>());
        expect((msg as WorkplaceIntentUnknownMessage).type, '');
      });

      test('correct message type for different intentId is treated as unknown', () {
        final raw = encode({'type': 'intent-other-id:ready'});
        final msg = WorkplaceIntentMessage.parse(intentId, raw);
        expect(msg, isA<WorkplaceIntentUnknownMessage>());
      });

      // Multiple colons in type — only exact suffix match counts
      test('type with multiple colons is unknown', () {
        final raw = encode({'type': 'intent-$intentId:ready:extra'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // Multiple "intent-" prefixes
      test('type prefixed twice is unknown', () {
        final raw = encode({'type': 'intent-intent-$intentId:ready'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // intentId repeated in type
      test('type with intentId repeated is unknown', () {
        final raw = encode({'type': 'intent-$intentId$intentId:ready'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // Suffix of intentId matches another intentId
      test('type matching suffix of intentId is unknown', () {
        // intentId = 'abc123'; 'bc123' is a suffix — must not match
        final raw = encode({'type': 'intent-bc123:ready'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // Upper-cased known action is unknown (case-sensitive)
      test('type with uppercase action is unknown', () {
        final raw = encode({'type': 'intent-$intentId:READY'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // Empty intentId passed to parse — only matches if message also has empty segment
      test('empty intentId only matches type with empty segment', () {
        final raw = encode({'type': 'intent-:ready'});
        expect(WorkplaceIntentMessage.parse('', raw), isA<WorkplaceIntentReadyMessage>());
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      // type value is not a string — impl uses `as String?` hard cast → throws TypeError
      test('non-string type field throws TypeError', () {
        final raw = encode({'type': 42});
        expect(
          () => WorkplaceIntentMessage.parse(intentId, raw),
          throwsA(isA<TypeError>()),
        );
      });

      // Whitespace around known type
      test('type with leading whitespace is unknown', () {
        final raw = encode({'type': ' intent-$intentId:ready'});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });

      test('type with trailing whitespace is unknown', () {
        final raw = encode({'type': 'intent-$intentId:ready '});
        expect(WorkplaceIntentMessage.parse(intentId, raw), isA<WorkplaceIntentUnknownMessage>());
      });
    });

    group('all known actions for arbitrary intentId', () {
      const otherId = 'xyz-999';

      for (final entry in {
        'ready': WorkplaceIntentReadyMessage,
        'readyToUse': WorkplaceIntentReadyToUseMessage,
        'error': WorkplaceIntentErrorMessage,
        'cancel': WorkplaceIntentCancelMessage,
        'hideCross': WorkplaceIntentHideCrossMessage,
        'showCross': WorkplaceIntentShowCrossMessage,
      }.entries) {
        test('${entry.key} action resolves correctly for intentId=$otherId', () {
          final raw = encode({'type': 'intent-$otherId:${entry.key}'});
          final msg = WorkplaceIntentMessage.parse(otherId, raw);
          expect(msg, isA<WorkplaceIntentMessage>());
          expect(msg.runtimeType, entry.value);
        });
      }

      test('done action resolves correctly for intentId=$otherId', () {
        final raw = encode({'type': 'intent-$otherId:done', 'document': []});
        final msg = WorkplaceIntentMessage.parse(otherId, raw);
        expect(msg, isA<WorkplaceIntentDoneMessage>());
        expect((msg as WorkplaceIntentDoneMessage).document, isEmpty);
      });
    });
  });
}
