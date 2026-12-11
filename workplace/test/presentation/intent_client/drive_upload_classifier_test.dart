import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/presentation/intent_client/drive_upload_classifier.dart';

import 'intent_client_fakes.dart';

void main() {
  final at = DateTime(2026);
  final refId = fakeReference().id;
  Map<String, dynamic> referencedBy(String id) => {
        'referenced_by': {
          'data': [
            {'type': 'io.cozy.mails.attachments', 'id': id},
          ],
        },
      };

  DriveUploadOutcome classify(Object? document, {int? expectedSize = 10}) =>
      classifyUploadDone(document, fakeUploadRequest(expectedSize: expectedSize), at);

  test('a non-map or id-less document is malformed', () {
    for (final document in [null, 'x', <String, dynamic>{}, {'_id': ''}]) {
      final outcome = classify(document) as DriveUploadUnconfirmed;
      expect(outcome.reason, DriveUnconfirmedReason.malformed);
      expect(outcome.dispatchedAt, at);
    }
  });

  test('reads the flat shape and the attributes shape', () {
    final flat = classify({'_id': 'f', 'name': 'a.pdf', 'size': 10, 'dir_id': 'd', 'path': '/p'});
    final nested = classify({
      'id': 'f',
      'attributes': {'name': 'a.pdf', 'size': '10'},
      'relationships': referencedBy(refId),
    });

    expect(
      (flat as DriveUploadSavedUnreferenced).file,
      const DriveStoredFile(fileId: 'f', name: 'a.pdf', dirId: 'd', path: '/p', size: 10),
    );
    expect((nested as DriveUploadSaved).file.size, 10);
  });

  test('a size different from the expected one is not saved', () {
    final outcome = classify({'_id': 'f', 'size': 11, 'relationships': referencedBy(refId)})
        as DriveUploadNotSaved;

    expect(outcome.reason, DriveNotSavedReason.sizeMismatch);
  });

  test('no size with a known expected size is not confirmed', () {
    for (final reference in [refId, 'other']) {
      final outcome = classify({'_id': 'f', 'relationships': referencedBy(reference)})
          as DriveUploadUnconfirmed;

      expect(outcome.reason, DriveUnconfirmedReason.unverifiable);
      expect(outcome.file?.fileId, 'f');
      expect(outcome.dispatchedAt, at);
    }
  });

  test('another reference does not count as referenced', () {
    final outcome = classify({'_id': 'f', 'size': 10, 'relationships': referencedBy('other')});

    expect(outcome, isA<DriveUploadSavedUnreferenced>());
  });

  test('a reference entry of another type does not count', () {
    final outcome = classify({
      '_id': 'f',
      'size': 10,
      'relationships': {
        'referenced_by': {
          'data': [
            {'type': 'io.cozy.other', 'id': refId},
          ],
        },
      },
    });

    expect(outcome, isA<DriveUploadSavedUnreferenced>());
  });

  test('without an expected size only the reference proves the save', () {
    final referenced = classify({'_id': 'f', 'relationships': referencedBy(refId)}, expectedSize: null);
    final bare = classify({'_id': 'f', 'size': 10}, expectedSize: null);

    expect(referenced, isA<DriveUploadSaved>());
    expect((bare as DriveUploadUnconfirmed).reason, DriveUnconfirmedReason.unverifiable);
    expect(bare.file?.fileId, 'f');
    expect(bare.dispatchedAt, at);
  });

  test('the sent reference among others still proves the save', () {
    final outcome = classify({
      '_id': 'f',
      'size': 10,
      'relationships': {
        'referenced_by': {
          'data': [
            {'type': 'io.cozy.mails.attachments', 'id': 'other'},
            {'type': 'io.cozy.files', 'id': refId},
            {'type': 'io.cozy.mails.attachments', 'id': refId},
          ],
        },
      },
    });

    expect(outcome, isA<DriveUploadSaved>());
  });

  test('an empty attachment saved as an empty file is saved', () {
    final outcome = classifyUploadDone(
      {'_id': 'f', 'size': 0, 'relationships': referencedBy(refId)},
      fakeUploadRequest(expectedSize: 0),
      at,
    );

    expect(outcome, isA<DriveUploadSaved>());
  });
}
