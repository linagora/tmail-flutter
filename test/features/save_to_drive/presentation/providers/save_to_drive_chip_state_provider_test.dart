import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../notifier/drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final emailKey = '${account.accountId.id.value}:email-1';
  final chipState = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: emailKey, blobId: 'blob-1'));
  final dueChipState = saveToDriveChipStateProvider(
    key,
    DriveChipKey(emailKey: emailKey, blobId: 'blob-1', hasKeyword: true),
  );

  late ProviderContainer container;
  late FakeDriveIntentClient client;

  setUp(() {
    client = FakeDriveIntentClient();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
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
  });

  test('is idle with nothing known', () {
    expect(container.read(chipState), LinagoraAttachmentDriveState.idle);
  });

  test('is checking while the email LOOKUP runs, idle after a null', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    container.listen(chipState, (_, _) {});
    container.listen(driveLookupSessionProvider(key), (_, _) {});

    container.read(driveLookupSessionProvider(key).notifier).onOpen(
          DriveLookupTarget(
            session: account.session,
            accountId: account.accountId,
            emailId: EmailId(Id('email-1')),
            blobIds: [Id('blob-1'), Id('blob-2')],
            keywords: {savedToDriveKeyword: true},
          ),
        );
    expect(container.read(chipState), LinagoraAttachmentDriveState.checking);
    expect(
      container.read(saveToDriveChipStateProvider(key, DriveChipKey(emailKey: emailKey, blobId: 'blob-2'))),
      LinagoraAttachmentDriveState.checking,
    );

    pending.complete(DriveLookupAnswered({'${account.accountId.id.value}:email-1:blob-1': null}, const {}));
    await Future<void>.delayed(Duration.zero);

    expect(container.read(chipState), LinagoraAttachmentDriveState.idle);
  });

  test('is checking while a save outcome is unknown', () {
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: account.accountId,
        emailKey: emailKey,
        generation: results.generation,
      ),
      'blob-1',
      BlobNotConfirmedResult(DateTime.now()),
    );
    container.listen(chipState, (_, _) {});

    expect(container.read(chipState), LinagoraAttachmentDriveState.checking);
  });

  test('is checking only on the file a LOOKUP was asked for', () {
    client.lookupAnswers.add(Completer<DriveLookupAnswer>().future);
    container.listen(driveLookupSessionProvider(key), (_, _) {});
    final otherChip = saveToDriveChipStateProvider(key, DriveChipKey(emailKey: emailKey, blobId: 'blob-2'));
    final lookup = container.read(driveLookupSessionProvider(key).notifier)
      ..register(DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: EmailId(Id('email-1')),
        blobIds: [Id('blob-1'), Id('blob-2')],
      ));

    unawaited(lookup.ensure(emailKey, forBlob: '$emailKey/blob-1'));

    expect(container.read(chipState), LinagoraAttachmentDriveState.checking);
    expect(container.read(otherChip), LinagoraAttachmentDriveState.idle);
  });

  group('LOOKUP due on open', () {
    test('is checking in the first frame for an email with the keyword', () {
      expect(container.read(dueChipState), LinagoraAttachmentDriveState.checking);
    });

    test('is idle without the keyword or a saved result', () {
      expect(container.read(chipState), LinagoraAttachmentDriveState.idle);
    });

    test('is idle once the LOOKUP was asked and got no answer', () async {
      container.listen(dueChipState, (_, _) {});
      container.listen(driveLookupSessionProvider(key), (_, _) {});
      client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {})));

      container.read(driveLookupSessionProvider(key).notifier).onOpen(
            DriveLookupTarget(
              session: account.session,
              accountId: account.accountId,
              emailId: EmailId(Id('email-1')),
              blobIds: [Id('blob-1')],
              keywords: {savedToDriveKeyword: true},
            ),
          );
      await Future<void>.delayed(Duration.zero);

      expect(container.read(driveLookupAskedProvider(key)), contains(emailKey));
      expect(container.read(dueChipState), LinagoraAttachmentDriveState.idle);
    });

    test('is idle when the stored LOOKUP is still fresh', () {
      final results = container.read(saveToDriveResultsProvider.notifier);
      results.writeLookup(
        EmailResultsScope(
          accountId: account.accountId,
          emailKey: emailKey,
          generation: results.generation,
        ),
        LookupAnswerBatch(
          fileIdByBlobId: const {'blob-1': null},
          startedAt: DateTime.now(),
          answeredAt: DateTime.now(),
          complete: true,
          savingBlobIds: const {},
        ),
      );

      expect(container.read(dueChipState), LinagoraAttachmentDriveState.idle);
    });

    DriveLookupTarget targetOf({required bool keyword}) => DriveLookupTarget(
          session: account.session,
          accountId: account.accountId,
          emailId: EmailId(Id('email-1')),
          blobIds: [Id('blob-1')],
          keywords: {if (keyword) savedToDriveKeyword: true},
        );

    void writeLookup(Map<String, String?> fileIdByBlobId, {required bool complete}) {
      final results = container.read(saveToDriveResultsProvider.notifier);
      results.writeLookup(
        EmailResultsScope(
          accountId: account.accountId,
          emailKey: emailKey,
          generation: results.generation,
        ),
        LookupAnswerBatch(
          fileIdByBlobId: fileIdByBlobId,
          startedAt: DateTime.now(),
          answeredAt: DateTime.now(),
          complete: complete,
          savingBlobIds: const {},
        ),
      );
    }

    test('onOpen marks the email asked when the stored LOOKUP is fresh', () {
      container.listen(dueChipState, (_, _) {});
      container.listen(driveLookupSessionProvider(key), (_, _) {});
      writeLookup(const {'blob-1': null}, complete: true);

      container.read(driveLookupSessionProvider(key).notifier).onOpen(targetOf(keyword: true));

      expect(container.read(driveLookupAskedProvider(key)), contains(emailKey));
      expect(container.read(driveLookupSessionProvider(key)), isEmpty);
      expect(container.read(dueChipState), LinagoraAttachmentDriveState.idle);
    });

    test('stays idle once asked when the stored LOOKUP is stale', () {
      container.listen(dueChipState, (_, _) {});
      container.read(driveLookupAskedProvider(key).notifier).mark(emailKey);

      expect(container.read(dueChipState), LinagoraAttachmentDriveState.idle);
    });

    test('is checking again once the asked mark is cleared on leaving the view', () async {
      container.listen(dueChipState, (_, _) {});
      final asked = container.read(driveLookupAskedProvider(key).notifier)..mark(emailKey);
      expect(container.read(dueChipState), LinagoraAttachmentDriveState.idle);

      asked.unmarkLater(emailKey);
      await Future<void>.delayed(Duration.zero);

      expect(container.read(dueChipState), LinagoraAttachmentDriveState.checking);
    });

    test('keeps the mark when the email is shown again before the clearing runs', () async {
      final asked = container.read(driveLookupAskedProvider(key).notifier)..mark(emailKey);
      container.listen(driveLookupAskedProvider(key), (_, _) {});

      asked.unmarkLater(emailKey);
      asked.mark(emailKey);
      await Future<void>.delayed(Duration.zero);

      expect(container.read(driveLookupAskedProvider(key)), contains(emailKey));
    });

    test('clearing the mark after the view closed does nothing', () async {
      final asked = container.read(driveLookupAskedProvider(key).notifier);
      container.dispose();

      asked.unmarkLater(emailKey);

      await Future<void>.delayed(Duration.zero);
    });

    test('onOpen without the keyword marks the email asked', () {
      container.listen(chipState, (_, _) {});

      container.read(driveLookupSessionProvider(key).notifier).onOpen(targetOf(keyword: false));

      expect(container.read(driveLookupAskedProvider(key)), contains(emailKey));
      expect(container.read(chipState), LinagoraAttachmentDriveState.idle);
    });

    test('is checking for a saved result on another file without the keyword', () {
      writeLookup(const {'blob-2': 'file-1'}, complete: false);

      expect(container.read(chipState), LinagoraAttachmentDriveState.checking);
    });

    test('tells a chip with the keyword from one without on the same file', () {
      container.listen(chipState, (_, _) {});
      container.listen(dueChipState, (_, _) {});

      expect(chipState, saveToDriveChipStateProvider(key, DriveChipKey(emailKey: emailKey, blobId: 'blob-1')));
      expect(container.read(chipState), LinagoraAttachmentDriveState.idle);
      expect(container.read(dueChipState), LinagoraAttachmentDriveState.checking);
    });

    test('onOpen asks for an email with a saved file but no keyword once the answer is stale', () async {
      final pending = Completer<DriveLookupAnswer>();
      client.lookupAnswers.add(pending.future);
      container.listen(driveLookupSessionProvider(key), (_, _) {});
      writeLookup(const {'blob-2': 'file-1'}, complete: false);

      container.read(driveLookupSessionProvider(key).notifier).onOpen(targetOf(keyword: false));

      expect(container.read(driveLookupSessionProvider(key)), contains(emailKey));
      pending.complete(const DriveLookupAnswered({}, {}));
      await Future<void>.delayed(Duration.zero);
    });

    test('a LOOKUP started without onOpen leaves the asked mark alone', () async {
      client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {})));
      container.listen(driveLookupAskedProvider(key), (_, _) {});
      container.listen(driveLookupSessionProvider(key), (_, _) {});
      final session = container.read(driveLookupSessionProvider(key).notifier)
        ..register(targetOf(keyword: true));

      await session.ensure(emailKey, force: true);

      expect(container.read(driveLookupAskedProvider(key)), isNot(contains(emailKey)));
    });

    test('is idle when LOOKUP is unsupported', () {
      final unsupported = ProviderContainer.test(
        overrides: [
          saveToDriveAvailabilityProvider.overrideWithValue(
            SaveToDriveAvailability(
              account: account,
              platformUrl: Uri.https('drive.example.com'),
              unsupported: const {WorkplaceAction.lookup},
            ),
          ),
        ],
      );

      expect(unsupported.read(dueChipState), LinagoraAttachmentDriveState.idle);
    });
  });
}
