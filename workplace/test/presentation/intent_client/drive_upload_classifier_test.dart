import 'package:flutter_test/flutter_test.dart';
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

    expect((flat as DriveUploadSaved).file.dirId, 'd');
    expect(flat.referenced, isFalse);
    expect((nested as DriveUploadSaved).file.size, 10);
    expect(nested.referenced, isTrue);
  });

  test('a size different from the expected one, or none, is a mismatch', () {
    for (final size in [11, null]) {
      final outcome = classify({'_id': 'f', 'size': size, 'relationships': referencedBy(refId)})
          as DriveUploadUnconfirmed;
      expect(outcome.reason, DriveUnconfirmedReason.sizeMismatch);
      expect(outcome.file?.fileId, 'f');
    }
  });

  test('another reference does not count as referenced', () {
    final outcome = classify({'_id': 'f', 'size': 10, 'relationships': referencedBy('other')});

    expect((outcome as DriveUploadSaved).referenced, isFalse);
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

    expect((outcome as DriveUploadSaved).referenced, isFalse);
  });

  test('without an expected size only the reference proves the save', () {
    final referenced = classify({'_id': 'f', 'relationships': referencedBy(refId)}, expectedSize: null);
    final bare = classify({'_id': 'f', 'size': 10}, expectedSize: null);

    expect((referenced as DriveUploadSaved).referenced, isTrue);
    expect((bare as DriveUploadUnconfirmed).reason, DriveUnconfirmedReason.unverifiable);
  });
}
