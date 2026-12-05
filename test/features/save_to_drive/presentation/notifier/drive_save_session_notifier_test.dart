import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final sessionProvider = driveSaveSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );
  const file = DriveStoredFile(fileId: 'file-1');
  const saved = DriveUploadSaved(file);

  final first = makeSaveTarget(account, 'blob-1');
  final second = makeSaveTarget(account, 'blob-2');

  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late FakeUnauthenticatedBlobAccessApi blobAccess;
  late DriveSaveSession session;
  late ProviderSubscription<Map<String, BlobActivity>> subscription;

  setUp(() {
    client = FakeDriveIntentClient();
    blobAccess = FakeUnauthenticatedBlobAccessApi();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(
          FakeWorkplaceAccessModeRunner(),
        ),
        unauthenticatedBlobAccessApiProvider.overrideWithValue(blobAccess),
        saveToDriveAvailabilityProvider.overrideWithValue(
          SaveToDriveAvailability(
            account: account,
            platformUrl: Uri.https('drive.example.com'),
            unsupported: const {},
          ),
        ),
      ],
    );
    container.read(activeAccountProvider.notifier).applySession(account.session);
    subscription = container.listen(sessionProvider, (_, _) {});
    session = container.read(sessionProvider.notifier);
  });

  Map<String, BlobActivity> activity() => container.read(sessionProvider);

  BlobDriveResult? resultOf(SaveToDriveTarget target) =>
      container.read(saveToDriveResultsProvider.notifier).resultOf(
            target.emailKey,
            target.attachment.blobId!.value,
          );

  // The fakes use only microtasks and the completers controlled by each test.
  Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);

  test('stores a saved upload and clears its activity', () async {
    client.outcomes['blob-1'] = Future.value(saved);

    session.saveOne(first);
    expect(activity(), {first.blobKey: BlobActivity.queued});
    await flushSaveQueue();

    expect(resultOf(first), isA<BlobSavedResult>().having((r) => r.file, 'file', file));
    expect(activity(), isEmpty);
    expect(client.uploadedBlobIds, ['blob-1']);
    expect(client.requests.single.url, blobAccess.blobUrl);
  });

  test('stores a saved unreferenced upload', () async {
    client.outcomes['blob-1'] = Future.value(const DriveUploadSavedUnreferenced(file));

    session.saveOne(first);
    await flushSaveQueue();

    expect(
      resultOf(first),
      isA<BlobSavedUnreferencedResult>().having((r) => r.file, 'file', file),
    );
    expect(activity(), isEmpty);
  });

  for (final reason in [DriveNotSavedReason.sizeMismatch, DriveNotSavedReason.quotaExceeded]) {
    test('clears activity without storing a result after ${reason.name}', () async {
      client.outcomes['blob-1'] = Future.value(DriveUploadNotSaved(reason));

      session.saveOne(first);
      expect(activity(), {first.blobKey: BlobActivity.queued});
      await flushSaveQueue();

      expect(client.uploadedBlobIds, ['blob-1']);
      expect(resultOf(first), isNull);
      expect(activity(), isEmpty);
    });
  }

  for (final timedOut in [false, true]) {
    final failure = timedOut ? 'times out' : 'is refused';
    test('skips upload and clears activity when the blob mint $failure', () async {
      if (timedOut) {
        blobAccess.error = const BlobAccessTimeout();
      } else {
        blobAccess.result = const BlobAccessRefused(BlobAccessDenied());
      }

      session.saveOne(first);
      await flushSaveQueue();

      expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
      expect(client.requests, isEmpty);
      expect(resultOf(first), isNull);
      expect(activity(), isEmpty);
    });
  }

  test('ignores a second save for a blob already being uploaded', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    expect(activity(), {first.blobKey: BlobActivity.saving});

    session.saveOne(first);
    expect(activity(), {first.blobKey: BlobActivity.saving});
    upload.complete(saved);
    await flushSaveQueue();

    expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
    expect(client.uploadedBlobIds, ['blob-1']);
    expect(activity(), isEmpty);
  });

  test('uploads two blobs in the order they were queued', () async {
    final firstUpload = Completer<DriveUploadOutcome>();
    final secondUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    client.outcomes['blob-2'] = secondUpload.future;

    session.saveOne(first);
    session.saveOne(second);
    await flushSaveQueue();

    expect(activity(), {
      first.blobKey: BlobActivity.saving,
      second.blobKey: BlobActivity.queued,
    });
    expect(client.uploadedBlobIds, ['blob-1']);

    firstUpload.complete(saved);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
    expect(activity(), {second.blobKey: BlobActivity.saving});
    expect(resultOf(first), isA<BlobSavedResult>());

    secondUpload.complete(saved);
    await flushSaveQueue();

    expect(activity(), isEmpty);
    expect(resultOf(second), isA<BlobSavedResult>());
  });

  test('disposing during an upload cancels its signal', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    expect(currentContext, isNull);
    expect(client.uploadedBlobIds, ['blob-1']);
    final signal = client.cancelSignal!;
    expect(signal.isCancelled, isFalse);

    container.dispose();
    expect(signal.isCancelled, isTrue);

    upload.complete(saved);
    await flushSaveQueue();
  });

  test('keeps a save that finishes after the view is left', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    subscription.close();
    await container.pump();
    upload.complete(saved);
    await flushSaveQueue();

    expect(resultOf(first), isA<BlobSavedResult>());
  });

  test('runs the next save after one fails', () async {
    client.outcomes['blob-1'] = Future.delayed(Duration.zero, () => throw StateError('boom'));
    client.outcomes['blob-2'] = Future.value(saved);

    session.saveOne(first);
    session.saveOne(second);
    await flushSaveQueue();
    await flushSaveQueue();

    expect(activity(), isEmpty);
    expect(resultOf(first), isNull);
    expect(resultOf(second), isA<BlobSavedResult>());
  });

  test('drops a save that finishes after the shown account was cleared', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    container.read(activeAccountProvider.notifier).clear();
    upload.complete(saved);
    await flushSaveQueue();

    expect(resultOf(first), isNull);
  });
}
