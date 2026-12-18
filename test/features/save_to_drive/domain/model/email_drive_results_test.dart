import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_drive_results.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';

void main() {
  final now = DateTime.utc(2026, 1, 1, 12);
  final stale = now.subtract(EmailDriveResults.lookupFreshFor + const Duration(seconds: 1));
  final fresh = now.subtract(const Duration(seconds: 1));
  final savedBlob = {'b': BlobSavedResult(const DriveStoredFile(fileId: 'f'), now)};

  bool due({
    bool hasKeyword = false,
    EmailDriveResults? stored,
    bool canLookup = true,
  }) =>
      isLookupDueOnOpen(hasKeyword: hasKeyword, stored: stored, canLookup: canLookup, now: now);

  group('isLookupDueOnOpen', () {
    test('is due for the keyword with nothing stored', () {
      expect(due(hasKeyword: true), isTrue);
    });

    test('is due for a saved result without the keyword when the answer is stale', () {
      expect(due(stored: EmailDriveResults(blobs: savedBlob, lookupAt: stale)), isTrue);
    });

    test('is not due without the keyword or a saved result', () {
      expect(due(), isFalse);
      expect(due(stored: EmailDriveResults(blobs: {'b': BlobSizeMismatchResult(now)})), isFalse);
    });

    test('is not due while the stored answer is fresh', () {
      expect(due(hasKeyword: true, stored: EmailDriveResults(lookupAt: fresh)), isFalse);
    });

    test('is not due when LOOKUP is not allowed', () {
      expect(due(hasKeyword: true, canLookup: false), isFalse);
    });
  });
}
