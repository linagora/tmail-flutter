import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

/// Counts the uploads that run at the same time.
class _OverlapClient extends FakeDriveIntentClient {
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) async {
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    try {
      return await super.upload(session, platformUrl, request, cancel: cancel);
    } finally {
      inFlight--;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final sessionProvider = driveSaveSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );
  const saved = DriveUploadSaved(DriveStoredFile(fileId: 'file-1'));
  final targets = [for (var i = 1; i <= 3; i++) makeSaveTarget(account, 'blob-$i')];

  late ProviderContainer container;
  late _OverlapClient client;
  late FakeUnauthenticatedBlobAccessApi blobAccess;
  late ProviderSubscription<Map<String, BlobActivity>> subscription;
  late Map<String, Completer<DriveUploadOutcome>> uploads;

  setUp(() {
    client = _OverlapClient();
    blobAccess = FakeUnauthenticatedBlobAccessApi();
    uploads = {for (final target in targets) target.attachment.blobId!.value: Completer()};
    uploads.forEach((blobId, upload) => client.outcomes[blobId] = upload.future);
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        blobAccessOverride(blobAccess),
        savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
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
  });

  // The fakes use only microtasks and the completers controlled by each test.
  Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);

  void saveAll() {
    final session = container.read(sessionProvider.notifier);
    for (final target in targets) {
      session.saveOne(target);
    }
  }

  Future<void> finish(String blobId, DriveUploadOutcome outcome) async {
    uploads[blobId]!.complete(outcome);
    await flushSaveQueue();
  }

  group('several Save presses', () {
    test('run one upload at a time, in tap order', () async {
      saveAll();
      await flushSaveQueue();
      await finish('blob-1', saved);
      await finish('blob-2', saved);
      await finish('blob-3', saved);

      expect(client.uploadedBlobIds, ['blob-1', 'blob-2', 'blob-3']);
      expect(client.maxInFlight, 1);
      expect(container.read(sessionProvider), isEmpty);
    });

    test('mint a blob URL only when the file gets its turn', () async {
      saveAll();
      await flushSaveQueue();

      expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
      expect(container.read(sessionProvider), {
        targets[0].blobKey: BlobActivity.saving,
        targets[1].blobKey: BlobActivity.queued,
        targets[2].blobKey: BlobActivity.queued,
      });

      await finish('blob-1', saved);
      expect(blobAccess.mintedBlobIds, [Id('blob-1'), Id('blob-2')]);
    });

    test(
      'leaving the view cuts the file in flight and never mints or uploads the queued ones',
      () async {
        saveAll();
        await flushSaveQueue();
        final stop = client.cancelSignal!;

        subscription.close();
        await container.pump();
        expect(stop.isCancelled, isTrue);

        await finish('blob-1', const DriveUploadNotSaved(DriveNotSavedReason.stopped));
        await flushSaveQueue();

        expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
        expect(client.uploadedBlobIds, ['blob-1']);
      },
    );
  });
}
