import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_one_end.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_failure_cause.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/email_save_queue.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  test('counts outcomes and gives stop causes precedence until the user stops', () {
    final queue = EmailSaveQueue('account:email');
    const file = DriveStoredFile(fileId: 'file');
    const firstCause = SaveToDriveFailureCause.notConfirmed;
    const stopCause = SaveToDriveFailureCause.driveFull;

    expect(queue.summary.isEmpty, isTrue);
    for (final end in [
      const SaveOneUploaded(DriveUploadSaved(file)),
      const SaveOneUploaded(DriveUploadSavedUnreferenced(file)),
      SaveOneUploaded(
        DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.utc(2026)),
      ),
      const SaveOneUploaded(DriveUploadNotSaved(DriveNotSavedReason.uploadError)),
      const SaveOneNotStarted(SaveToDriveFailureCause.blobAccess),
    ]) {
      _takeNext(queue).ended(end, null);
    }

    const expected = SaveRunSummary(
      saved: 2, savedUnreferenced: 1, notSaved: 2, notConfirmed: 1,
      cause: firstCause, userStop: false, stopped: false,
    );
    expect(queue.summary, expected);
    expect(queue.summary.counted, 5);
    expect(queue.summary.isEmpty, isFalse);
    expect(queue.summary.hasFailure, isTrue);

    queue.stopOn(stopCause);
    expect(queue.summary.cause, stopCause);
    expect(queue.summary.stopped, isTrue);
    queue.stopByUser();
    expect(queue.summary, const SaveRunSummary(
      saved: 2, savedUnreferenced: 1, notSaved: 2, notConfirmed: 1,
      cause: null, userStop: true, stopped: true,
    ));
  });

  test('a file in hand ends once', () {
    final queue = EmailSaveQueue('account:email');
    _takeNext(queue)
      ..ended(const SaveOneUploaded(DriveUploadSaved(DriveStoredFile(fileId: 'file'))), null)
      ..cut()
      ..foundSaved();

    expect(queue.done, 1);
    expect(queue.summary.saved, 1);
    expect(queue.summary.notSaved, 0);
  });

  test('done and pending add up to the total through each file end', () {
    final queue = EmailSaveQueue('account:email');
    for (var i = 0; i < 4; i++) {
      queue.add(_item('blob-$i'));
    }
    var pending = 4;
    void expectAddUp() => expect(queue.done + pending, queue.total);
    expectAddUp();

    for (final end in <void Function()>[
      () => queue.ended(const SaveOneSilent(), null),
      queue.foundSaved,
      queue.cut,
    ]) {
      queue.take();
      pending--;
      end();
      expectAddUp();
    }
    expect(queue.summary.counted, 1);
  });

  final stops = <String, (List<QueuedSave> Function(EmailSaveQueue), int)>{
    'a user stop': ((queue) => queue.stopByUser(), 2),
    'a stop cause': ((queue) => queue.stopOn(SaveToDriveFailureCause.driveFull), 2),
    'the end of the run': ((queue) => queue.dropPending(), 2),
    'a discard': ((queue) => queue.discard(), 0),
  };
  for (final MapEntry(key: name, value: (stop, notSaved)) in stops.entries) {
    test('$name takes the pending files out of the queue', () {
      final items = [_item('a'), _item('b')];
      final queue = EmailSaveQueue('account:email')
        ..add(items.first)
        ..add(items.last);

      expect(stop(queue), items);
      expect(queue.hasPending, isFalse);
      expect(queue.done, 0);
      expect(queue.summary.notSaved, notSaved);
    });
  }
}

QueuedSave _item(String blobId) => (
      target: makeSaveTarget(ActiveAccount.personal(DelegationFixtures.session()), blobId),
      generation: 0,
    );

EmailSaveQueue _takeNext(EmailSaveQueue queue) => queue
  ..add(_item('blob'))
  ..take();
