import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_chip_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_email_shown_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late ProviderContainer container;
  late SaveToDriveResultsNotifier results;

  final t0 = DateTime.utc(2026, 12, 4, 10);
  final alice = DelegationFixtures.aliceAccountId;
  const emailKey = 'account:email-1';

  final saved = BlobSavedResult(const DriveStoredFile(fileId: 'file-1'), t0);
  final unreferenced = BlobSavedUnreferencedResult(const DriveStoredFile(fileId: 'file-2'), t0);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    results = container.read(saveToDriveResultsProvider.notifier);
  });

  EmailResultsScope scopeOf(String key, [int? generation]) => EmailResultsScope(
        accountId: alice,
        emailKey: key,
        generation: generation ?? results.generation,
      );

  void save(String blobId, BlobDriveResult result, {String key = emailKey}) =>
      results.writeSaveOutcome(scopeOf(key), blobId, result);

  void lookup(
    Map<String, String?> answer, {
    DateTime? startedAt,
    DateTime? answeredAt,
    Set<String> saving = const {},
  }) =>
      results.writeLookup(
        scopeOf(emailKey),
        LookupAnswerBatch(
          fileIdByBlobId: answer,
          startedAt: startedAt ?? t0,
          answeredAt: answeredAt ?? t0.add(const Duration(seconds: 5)),
          savingBlobIds: saving,
        ),
      );

  test('stores save outcomes by email and blob ID', () {
    expect(results.resultOf(emailKey, 'blob-1'), isNull);

    save('blob-1', saved);
    save('blob-2', unreferenced);
    save('blob-1', unreferenced, key: 'account:email-2');

    expect(results.resultOf(emailKey, 'blob-1'), same(saved));
    expect(results.resultOf(emailKey, 'blob-2'), same(unreferenced));
    expect(results.resultOf('account:email-2', 'blob-1'), same(unreferenced));
    expect(results.resultOf('account:email-2', 'blob-2'), isNull);
  });

  group('lookup answers', () {
    test('a hit stores a found result and a null clears saved and found', () {
      save('blob-1', saved);
      lookup({'blob-1': null, 'blob-2': 'file-9'});

      expect(results.resultOf(emailKey, 'blob-1'), isNull);
      expect(results.resultOf(emailKey, 'blob-2'), isA<BlobFoundResult>());

      lookup({'blob-2': null}, startedAt: t0.add(const Duration(minutes: 2)));
      expect(results.resultOf(emailKey, 'blob-2'), isNull);
    });

    test('a null keeps a file saved without a reference', () {
      save('blob-2', unreferenced);
      lookup({'blob-2': null});
      expect(results.resultOf(emailKey, 'blob-2'), same(unreferenced));
    });

    test('a hit keeps a size mismatch and a null clears it', () {
      final mismatch = BlobSizeMismatchResult(t0);
      save('blob-1', mismatch);
      lookup({'blob-1': 'file-1'});
      expect(results.resultOf(emailKey, 'blob-1'), same(mismatch));

      lookup({'blob-1': null});
      expect(results.resultOf(emailKey, 'blob-1'), isNull);
    });

    test('a hit on the saved file keeps its save result', () {
      save('blob-1', saved);
      lookup({'blob-1': 'file-1'});
      expect(results.resultOf(emailKey, 'blob-1'), same(saved));
    });

    test('a hit recovers a not-confirmed result', () {
      save('blob-1', BlobNotConfirmedResult(t0));
      lookup({'blob-1': 'file-1'});
      expect(results.resultOf(emailKey, 'blob-1'), isA<BlobFoundResult>());
    });

    test('a blob without an answer keeps its state', () {
      save('blob-1', saved);
      lookup({'blob-2': null});
      expect(results.resultOf(emailKey, 'blob-1'), same(saved));
    });

    test('ignores a blob written after the LOOKUP started, even a null after a newer outcome', () {
      save('blob-1', saved);
      save('blob-2', BlobNotConfirmedResult(t0.add(const Duration(seconds: 1))));
      lookup({'blob-1': null, 'blob-2': null}, startedAt: t0.subtract(const Duration(seconds: 1)));

      expect(results.resultOf(emailKey, 'blob-1'), same(saved));
      expect(results.resultOf(emailKey, 'blob-2'), isA<BlobNotConfirmedResult>());
    });

    test('ignores a blob that is saving', () {
      lookup({'blob-1': 'file-1'}, saving: {'blob-1'});
      expect(results.resultOf(emailKey, 'blob-1'), isNull);
    });
  });

  test('a LOOKUP answer is fresh for 60 seconds', () {
    lookup({'blob-1': null}, answeredAt: t0);

    expect(results.isLookupFresh(emailKey, t0.add(const Duration(seconds: 59))), isTrue);
    expect(results.isLookupFresh(emailKey, t0.add(const Duration(seconds: 60))), isFalse);
    expect(results.isLookupFresh('account:email-2', t0), isFalse);
  });

  test('a save outcome keeps the LOOKUP answer fresh', () {
    lookup({'blob-1': null}, answeredAt: t0);
    save('blob-2', saved);

    expect(results.isLookupFresh(emailKey, t0.add(const Duration(seconds: 59))), isTrue);
  });

  group('chip state', () {
    final chip = saveToDriveChipStateProvider(
      DriveSaveScopeKey(accountId: DelegationFixtures.aliceAccountId, anchorId: 'email-1'),
      const DriveChipKey(emailKey: emailKey, blobId: 'blob-1'),
    );

    test('a file found by LOOKUP shows saved', () {
      fakeAsync((async) {
        lookup({'blob-1': 'file-1'});
        expect(container.read(chip), LinagoraAttachmentDriveState.saved);
      });
    });

    test('a file saved without a reference shows saved', () {
      fakeAsync((async) {
        save('blob-1', unreferenced);
        expect(container.read(chip), LinagoraAttachmentDriveState.saved);
      });
    });
  });

  group('eviction', () {
    test('drops an email 5 minutes after its last write while no view shows it', () {
      fakeAsync((async) {
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 4, seconds: 59));
        expect(results.resultOf(emailKey, 'blob-1'), isNotNull);

        async.elapse(const Duration(seconds: 1));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
        expect(container.read(saveToDriveResultsProvider), isEmpty);
      });
    });

    test('a write restarts the timer', () {
      fakeAsync((async) {
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 4));
        save('blob-2', unreferenced);
        async.elapse(const Duration(minutes: 4));
        expect(results.resultOf(emailKey, 'blob-1'), isNotNull);

        async.elapse(const Duration(minutes: 1));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('keeps an email while a view shows it, past the 5 minutes', () {
      fakeAsync((async) {
        results.show(emailKey);
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 20));
        expect(results.resultOf(emailKey, 'blob-1'), isNotNull);

        results.hide(emailKey);
        async.elapse(const Duration(minutes: 5));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('a view that hides before the 5 minutes end does not extend them', () {
      fakeAsync((async) {
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 4));
        results.show(emailKey);
        async.elapse(const Duration(seconds: 30));
        results.hide(emailKey);
        async.elapse(const Duration(seconds: 29));
        expect(results.resultOf(emailKey, 'blob-1'), isNotNull);

        async.elapse(const Duration(seconds: 1));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('a view that hides after the 5 minutes ended drops the email at once', () {
      fakeAsync((async) {
        results.show(emailKey);
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 20));

        results.hide(emailKey);
        async.elapse(Duration.zero);
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('a write after the 5 minutes ended while shown restarts the timer', () {
      fakeAsync((async) {
        results.show(emailKey);
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 6));

        save('blob-2', unreferenced);
        results.hide(emailKey);
        async.elapse(const Duration(minutes: 4));
        expect(results.resultOf(emailKey, 'blob-2'), isNotNull);

        async.elapse(const Duration(minutes: 1));
        expect(results.resultOf(emailKey, 'blob-2'), isNull);
      });
    });

    test('a watching view keeps the email until it stops watching', () {
      fakeAsync((async) {
        final watch = container.listen(driveEmailShownProvider(emailKey), (_, __) {});
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 20));
        expect(results.resultOf(emailKey, 'blob-1'), isNotNull);

        watch.close();
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 5));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('a chip keeps its email while it shows, past the 5 minutes', () {
      fakeAsync((async) {
        final key = DriveSaveScopeKey(accountId: alice, anchorId: 'email-1');
        final chip = container.listen(
          saveToDriveChipStateProvider(key, const DriveChipKey(emailKey: emailKey, blobId: 'blob-1')),
          (_, __) {},
        );
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 20));
        expect(chip.read(), LinagoraAttachmentDriveState.saved);

        chip.close();
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 5));
        expect(results.resultOf(emailKey, 'blob-1'), isNull);
      });
    });

    test('a view that stops watching while the app shuts down evicts nothing after', () {
      fakeAsync((async) {
        container.listen(driveEmailShownProvider(emailKey), (_, __) {});
        save('blob-1', saved);
        async.elapse(const Duration(minutes: 6));

        container.dispose();
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 1));
      });
    });

    test('keeps an email with a not-confirmed result', () {
      fakeAsync((async) {
        save('blob-1', BlobNotConfirmedResult(t0));
        async.elapse(const Duration(hours: 1));
        expect(results.resultOf(emailKey, 'blob-1'), isA<BlobNotConfirmedResult>());
      });
    });
  });

  group('clearing', () {
    test('clears results when the active account changes', () {
      final activeAccount = container.read(activeAccountProvider.notifier);
      final key = '${alice.id.value}:email-1';
      results.writeSaveOutcome(scopeOf(key), 'blob-1', saved);

      expect(activeAccount.select(DelegationFixtures.bobAccountId), isTrue);

      expect(results.resultOf(key, 'blob-1'), isNull);
      expect(container.read(saveToDriveResultsProvider), isEmpty);
    });

    test('ignores a late result of an account that is no longer shown', () {
      final generation = results.generation;
      container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);

      results.writeSaveOutcome(scopeOf(emailKey, generation), 'blob-1', saved);

      expect(container.read(saveToDriveResultsProvider), isEmpty);
    });

    test('ignores a result for an account other than the shown one', () {
      results.writeSaveOutcome(
        EmailResultsScope(
          accountId: DelegationFixtures.bobAccountId,
          emailKey: emailKey,
          generation: results.generation,
        ),
        'blob-1',
        saved,
      );

      expect(container.read(saveToDriveResultsProvider), isEmpty);
    });

    test('drops a result that started before a logout, even for the same account again', () {
      final generation = results.generation;
      final activeAccount = container.read(activeAccountProvider.notifier);
      activeAccount.clear();
      activeAccount.applySession(DelegationFixtures.session());

      results.writeSaveOutcome(scopeOf(emailKey, generation), 'blob-1', saved);
      results.writeLookup(
        scopeOf(emailKey, generation),
        LookupAnswerBatch(
          fileIdByBlobId: {'blob-1': 'file-1'},
          startedAt: t0,
          answeredAt: t0,
        ),
      );

      expect(container.read(saveToDriveResultsProvider), isEmpty);
    });
  });
}
