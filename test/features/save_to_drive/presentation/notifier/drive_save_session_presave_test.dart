import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final saveProvider = driveSaveSessionProvider(key);
  final lookupProvider = driveLookupSessionProvider(key);
  final target = makeSaveTarget(account, 'blob-1');
  final lookupTarget = DriveLookupTarget(
    session: account.session,
    accountId: account.accountId,
    emailId: EmailId(Id('email-1')),
    blobIds: [Id('blob-1'), Id('blob-2')],
  );

  late ProviderContainer container;
  late FakeDriveIntentClient client;

  setUp(() {
    client = FakeDriveIntentClient();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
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
    container.listen(saveProvider, (_, _) {});
    container.listen(lookupProvider, (_, _) {});
    container.read(lookupProvider.notifier).register(lookupTarget);
  });

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  DriveLookupAnswered answered(Map<String, String?> byBlobId) => DriveLookupAnswered({
        for (final e in byBlobId.entries)
          '${account.accountId.id.value}:email-1:${e.key}': e.value,
      }, const {});

  void save() {
    container.read(saveProvider.notifier).saveOne(target);
  }

  Future<void> saveBothBlobs() async {
    for (final (blobId, fileId) in [('blob-1', 'f'), ('blob-2', 'g')]) {
      client.outcomes[blobId] = Future.value(DriveUploadSaved(DriveStoredFile(fileId: fileId)));
    }
    save();
    container.read(saveProvider.notifier).saveOne(makeSaveTarget(account, 'blob-2'));
    await flush();
    await flush();
  }

  BlobDriveResult? stored() => container
      .read(saveToDriveResultsProvider.notifier)
      .resultOf(target.emailKey, 'blob-1');

  test('a hit before the save skips the upload', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1'})));

    save();
    await flush();

    expect(client.requests, isEmpty);
    expect(stored(), isA<BlobFoundResult>());
  });

  test('a null answer lets the upload go on', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null})));
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));

    save();
    await flush();

    expect(client.uploadedBlobIds, ['blob-1']);
  });

  test('no answer still lets the upload go on', () async {
    client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {'x': DriveLookupGap.timeout})));
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));

    save();
    await flush();

    expect(client.uploadedBlobIds, ['blob-1']);
  });

  test('a fresh stored answer is reused by a later run', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null, 'blob-2': null})));
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    save();
    await flush();
    await flush();
    expect(container.read(saveProvider), isEmpty);

    client.outcomes['blob-2'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'g')));
    container.read(saveProvider.notifier).saveOne(makeSaveTarget(account, 'blob-2'));
    await flush();
    await flush();

    expect(client.lookedUp, hasLength(1));
    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
  });

  test('a stored answer older than 60 s asks Drive again', () async {
    final results = container.read(saveToDriveResultsProvider.notifier);
    final answeredAt = DateTime.now()
        .subtract(SaveToDriveResultsNotifier.lookupFreshFor + const Duration(seconds: 1));
    results.writeLookup(
      EmailResultsScope(accountId: account.accountId, emailKey: target.emailKey, generation: results.generation),
      LookupAnswerBatch(fileIdByBlobId: const {'blob-1': null}, startedAt: answeredAt, answeredAt: answeredAt),
    );
    client.lookupAnswers.add(Future.value(answered({'blob-1': null})));
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));

    save();
    await flush();

    expect(client.lookedUp, hasLength(1));
    expect(client.uploadedBlobIds, ['blob-1']);
  });

  test('the pre-save LOOKUP shows Checking on the saved file only', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    final chipA = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: target.emailKey, blobId: 'blob-1'));
    final chipB = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: target.emailKey, blobId: 'blob-2'));
    container.listen(chipA, (_, _) {});
    container.listen(chipB, (_, _) {});

    save();
    await flush();

    expect(container.read(lookupProvider), {target.blobKey});
    expect(container.read(chipA), LinagoraAttachmentDriveState.checking);
    expect(container.read(chipB), LinagoraAttachmentDriveState.idle);

    pending.complete(answered({'blob-1': 'file-1', 'blob-2': null}));
    await flush();
    expect(container.read(lookupProvider), isEmpty);
  });

  test('a save that joins the LOOKUP on open keeps Checking on every file', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    final chipB = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: target.emailKey, blobId: 'blob-2'));
    container.listen(chipB, (_, _) {});
    unawaited(container.read(lookupProvider.notifier).ensure(target.emailKey));

    save();
    await flush();

    expect(container.read(lookupProvider), {target.emailKey, target.blobKey});
    expect(container.read(chipB), LinagoraAttachmentDriveState.checking);

    pending.complete(answered({'blob-1': null, 'blob-2': null}));
    await flush();
    expect(container.read(lookupProvider), isEmpty);
  });

  test('a second file pressed while the first checks asks Drive once and skips a found file', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    final chipB = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: target.emailKey, blobId: 'blob-2'));
    container.listen(chipB, (_, _) {});

    save();
    await flush();
    container.read(saveProvider.notifier).saveOne(makeSaveTarget(account, 'blob-2'));
    await flush();
    expect(container.read(chipB), LinagoraAttachmentDriveState.checking);
    pending.complete(answered({'blob-1': null, 'blob-2': 'file-2'}));
    await flush();
    await flush();
    expect(container.read(chipB), LinagoraAttachmentDriveState.saved);

    expect(client.lookedUp, hasLength(1));
    expect(client.requests.map((r) => r.reference.blobId), ['blob-1']);
  });

  test('a file of another email queued behind the pre-save LOOKUP stays Saving', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    final otherTarget = SaveToDriveTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: EmailId(Id('email-2')),
      attachment: Attachment(blobId: Id('blob-9'), name: 'blob-9.pdf'),
    );
    client.outcomes['blob-9'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f9')));
    final otherChip = saveToDriveChipStateProvider(
      key,
      DriveChipKey(emailKey: otherTarget.emailKey, blobId: 'blob-9'),
    );
    container.listen(otherChip, (_, _) {});

    save();
    await flush();
    container.read(saveProvider.notifier).saveOne(otherTarget);
    await flush();

    expect(container.read(lookupProvider), {target.blobKey});
    expect(container.read(saveProvider)[otherTarget.blobKey], BlobActivity.queued);
    expect(container.read(otherChip), LinagoraAttachmentDriveState.saving);

    pending.complete(answered({'blob-1': null}));
    await flush();
    await flush();
  });

  test('a file queued behind an upload stays Saving while another file of its email recovers', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null, 'blob-2': null})));
    final recovery = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(recovery.future);
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-2'] = upload.future;
    client.outcomes['blob-3'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f3')));
    final queuedTarget = makeSaveTarget(account, 'blob-3');
    final queuedChip = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: target.emailKey, blobId: 'blob-3'));
    container.listen(queuedChip, (_, _) {});

    container.read(saveProvider.notifier).saveOne(makeSaveTarget(account, 'blob-2'));
    await flush();
    container.read(saveProvider.notifier).saveOne(queuedTarget);
    await flush();
    container.read(lookupProvider.notifier).scheduleRecovery(
          account.accountId,
          target.emailKey,
          'blob-1',
          DateTime.now().subtract(const Duration(seconds: 20)),
        );
    await flush();
    await flush();

    expect(container.read(lookupProvider), {target.blobKey});
    expect(container.read(saveProvider)[queuedTarget.blobKey], BlobActivity.queued);
    expect(container.read(queuedChip), LinagoraAttachmentDriveState.saving);

    recovery.complete(answered({'blob-1': null}));
    upload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    await flush();
    await flush();
  });

  test('a save joins the LOOKUP already running', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    unawaited(container.read(lookupProvider.notifier).ensure(target.emailKey));

    save();
    pending.complete(answered({'blob-1': 'file-1'}));
    await flush();

    expect(client.lookedUp, hasLength(1));
    expect(client.requests, isEmpty);
  });

  test('an unknown outcome stores not confirmed and schedules the recovery', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null})));
    client.outcomes['blob-1'] = Future.value(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now()),
    );

    save();
    await flush();

    expect(stored(), isA<BlobNotConfirmedResult>());
    expect(
      container.read(lookupProvider.notifier).recoveryOf(target.blobKey),
      isNotNull,
    );
  });

  test('no answer asks Drive once for the whole run', () async {
    client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {'x': DriveLookupGap.timeout})));
    await saveBothBlobs();

    expect(client.lookedUp, hasLength(1));
    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
  });

  test('a run that moves to another email asks Drive for that email too', () async {
    final otherTarget = SaveToDriveTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: EmailId(Id('email-2')),
      attachment: Attachment(blobId: Id('blob-9'), name: 'blob-9.pdf'),
    );
    container.read(lookupProvider.notifier).register(DriveLookupTarget(
          session: account.session,
          accountId: account.accountId,
          emailId: EmailId(Id('email-2')),
          blobIds: [Id('blob-9')],
        ));
    final firstUpload = Completer<DriveUploadOutcome>();
    client.lookupAnswers
      ..add(Future.value(answered({'blob-1': null})))
      ..add(Future.value(DriveLookupAnswered(
        {'${account.accountId.id.value}:email-2:blob-9': 'file-9'},
        const {},
      )));
    client.outcomes['blob-1'] = firstUpload.future;

    save();
    await flush();
    container.read(saveProvider.notifier).saveOne(otherTarget);
    firstUpload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await flush();
    await flush();

    expect(client.lookedUp, hasLength(2));
    expect(client.uploadedBlobIds, ['blob-1']);
  });

  test('the save waits for a pending LOOKUP before it mints or uploads', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;
    final chipProvider = saveToDriveChipStateProvider(
      key,
      DriveChipKey(emailKey: target.emailKey, blobId: 'blob-1'),
    );

    save();
    await flush();

    expect(client.requests, isEmpty);
    expect(container.read(saveProvider)[target.blobKey], BlobActivity.queued);
    expect(container.read(chipProvider), LinagoraAttachmentDriveState.checking);

    pending.complete(answered({'blob-1': null, 'blob-2': null}));
    await flush();

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(container.read(chipProvider), LinagoraAttachmentDriveState.saving);

    upload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await flush();
  });

  test('a save on a second email waits for that email\'s own LOOKUP', () async {
    container.read(lookupProvider.notifier).register(
          DriveLookupTarget(
            session: account.session,
            accountId: account.accountId,
            emailId: EmailId(Id('email-2')),
            blobIds: [Id('blob-3')],
          ),
        );
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers
      ..add(Future.value(answered({'blob-1': null})))
      ..add(pending.future);
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    client.outcomes['blob-3'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'h')));
    final second = makeSaveTarget(account, 'blob-3', emailId: 'email-2');

    save();
    container.read(saveProvider.notifier).saveOne(second);
    await flush();
    await flush();

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(container.read(saveProvider)[second.blobKey], BlobActivity.queued);

    pending.complete(DriveLookupAnswered({
      '${account.accountId.id.value}:email-2:blob-3': 'file-3',
    }, const {}));
    await flush();
    await flush();

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(
      container.read(saveToDriveResultsProvider.notifier).resultOf(second.emailKey, 'blob-3'),
      isA<BlobFoundResult>(),
    );
  });
}
