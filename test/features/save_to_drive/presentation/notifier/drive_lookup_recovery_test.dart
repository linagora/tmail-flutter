import 'dart:async';

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';

import '../../../../fixtures/capturing_log_handler.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final lookupProvider = driveLookupSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );
  final target = DriveLookupTarget(
    session: account.session,
    accountId: account.accountId,
    emailId: EmailId(Id('email-1')),
    blobIds: [Id('blob-1')],
  );
  final emailKey = target.emailKey;

  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late DriveLookupSession lookup;
  late SaveToDriveResultsNotifier results;
  // Set to keep the app in the background until it completes.
  Completer<void>? background;

  setUp(() {
    background = null;
    client = FakeDriveIntentClient();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        foregroundGateProvider.overrideWithValue((cancelled) => background == null
            ? Future.value()
            : Future.any([background!.future, cancelled])),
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
    container.listen(lookupProvider, (_, _) {});
    lookup = container.read(lookupProvider.notifier);
    results = container.read(saveToDriveResultsProvider.notifier);
  });

  void storeUnconfirmed(DateTime dispatchedAt) => results.writeSaveOutcome(
        EmailResultsScope(
          accountId: account.accountId,
          emailKey: emailKey,
          generation: results.generation,
        ),
        'blob-1',
        BlobNotConfirmedResult(DateTime.now(), dispatchedAt: dispatchedAt),
      );

  void answerWith(Map<String, String?> byBlobId, {bool empty = false}) =>
      client.lookupAnswers.add(Future.value(DriveLookupAnswered(
        empty
            ? const {}
            : {
                for (final e in byBlobId.entries)
                  '${account.accountId.id.value}:email-1:${e.key}': e.value,
              },
        empty ? {'x': DriveLookupGap.timeout} : const {},
      )));

  BlobDriveResult? stored() => results.resultOf(emailKey, 'blob-1');

  void scheduleAt(DateTime dispatchedAt) {
    lookup.register(target);
    storeUnconfirmed(dispatchedAt);
    lookup.scheduleRecovery(account.accountId, emailKey, 'blob-1', dispatchedAt);
  }

  test('the recovery LOOKUP shows Checking on that file only', () {
    fakeAsync((async) {
      final pending = Completer<DriveLookupAnswer>();
      client.lookupAnswers.add(pending.future);
      scheduleAt(DateTime.now());

      async.elapse(const Duration(seconds: 16));
      expect(container.read(lookupProvider), {'$emailKey/blob-1'});

      pending.complete(const DriveLookupAnswered({}, {}));
      async.flushMicrotasks();
      expect(container.read(lookupProvider), isEmpty);
    });
  });

  test('runs the LOOKUP no earlier than 15 s after dispatch', () {
    fakeAsync((async) {
      answerWith({'blob-1': 'file-1'});
      scheduleAt(DateTime.now());

      async.elapse(const Duration(seconds: 14));
      expect(client.lookedUp, isEmpty);

      async.elapse(const Duration(seconds: 2));
      expect(client.lookedUp, hasLength(1));
    });
  });

  test('the recovery LOOKUP waits for the app to be in the foreground', () {
    fakeAsync((async) {
      final away = background = Completer<void>();
      answerWith({'blob-1': 'file-1'});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));

      async.elapse(const Duration(minutes: 1));
      expect(client.lookedUp, isEmpty);
      expect(stored(), isA<BlobNotConfirmedResult>());

      away.complete();
      async.flushMicrotasks();
      expect(client.lookedUp, hasLength(1));
      expect(stored(), isA<BlobFoundResult>());
    });
  });

  test('leaving the view while the app is away runs no LOOKUP', () {
    fakeAsync((async) {
      final away = background = Completer<void>();
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));
      async.elapse(const Duration(seconds: 1));
      var completed = false;
      lookup.recoveryOf('$emailKey/blob-1')!.then((_) => completed = true);

      container.invalidate(lookupProvider);
      async.flushMicrotasks();
      away.complete();
      async.flushMicrotasks();

      expect(completed, isTrue);
      expect(client.lookedUp, isEmpty);
    });
  });

  test('a hit turns the unknown outcome into a found file', () {
    fakeAsync((async) {
      answerWith({'blob-1': 'file-1'});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));

      async.elapse(const Duration(seconds: 1));

      expect(stored(), isA<BlobFoundResult>());
    });
  });

  test('a null answer returns the file to idle and keeps the LOOKUP fresh', () {
    fakeAsync((async) {
      answerWith({'blob-1': null});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));

      async.elapse(const Duration(seconds: 1));

      expect(stored(), isNull);
      expect(results.isLookupFresh(emailKey, DateTime.now().add(const Duration(seconds: 1))), isTrue);

      unawaited(lookup.ensure(emailKey));
      async.flushMicrotasks();

      expect(client.lookedUp, hasLength(1));
    });
  });

  test('no answer returns the file to idle', () {
    fakeAsync((async) {
      answerWith(const {}, empty: true);
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));

      async.elapse(const Duration(seconds: 1));

      expect(stored(), isNull);
    });
  });

  test('the recovery is awaitable and then gone', () {
    fakeAsync((async) {
      answerWith({'blob-1': null});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));
      expect(lookup.recoveryOf('$emailKey/blob-1'), isNotNull);

      async.elapse(const Duration(seconds: 1));

      expect(lookup.recoveryOf('$emailKey/blob-1'), isNull);
    });
  });

  test('reopening the email recovers a save that was cut', () {
    fakeAsync((async) {
      answerWith({'blob-1': 'file-1'});
      storeUnconfirmed(DateTime.now().subtract(const Duration(seconds: 20)));

      lookup.onOpen(target);
      async.elapse(const Duration(seconds: 1));

      expect(stored(), isA<BlobFoundResult>());
    });
  });

  test('leaving the view cancels the pending recovery', () {
    fakeAsync((async) {
      scheduleAt(DateTime.now());

      container.invalidate(lookupProvider);
      async.elapse(const Duration(seconds: 30));

      expect(client.lookedUp, isEmpty);
    });
  });

  test('scheduling twice runs one LOOKUP', () {
    fakeAsync((async) {
      answerWith({'blob-1': null});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));
      lookup.scheduleRecovery(account.accountId, emailKey, 'blob-1', DateTime.now());

      async.elapse(const Duration(seconds: 20));

      expect(client.lookedUp, hasLength(1));
    });
  });

  test('leaving the view completes a recovery a save may wait on', () {
    fakeAsync((async) {
      scheduleAt(DateTime.now());
      var completed = false;
      lookup.recoveryOf('$emailKey/blob-1')!.then((_) => completed = true);

      container.invalidate(lookupProvider);
      async.flushMicrotasks();

      expect(completed, isTrue);
    });
  });

  test('no answer leaves the email stale so a retry asks again', () {
    fakeAsync((async) {
      answerWith(const {}, empty: true);
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 20)));

      async.elapse(const Duration(seconds: 1));

      expect(results.isLookupFresh(emailKey, DateTime.now()), isFalse);
    });
  });

  test('a recovery that waits for a LOOKUP asked during the upload keeps no answer of it fresh', () {
    fakeAsync((async) {
      final asked = Completer<DriveLookupAnswer>();
      client.lookupAnswers.add(asked.future);
      answerWith(const {}, empty: true);
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 14)));

      // Asked while blob-1 was still uploading, answers after the recovery is due.
      unawaited(lookup.ensure(emailKey));
      async.elapse(const Duration(seconds: 1));
      asked.complete(DriveLookupAnswered(
        {'${account.accountId.id.value}:email-1:blob-1': null},
        const {},
      ));
      async.flushMicrotasks();

      expect(client.lookedUp, hasLength(2));
      expect(stored(), isNull);
      expect(results.isLookupFresh(emailKey, DateTime.now()), isFalse);
    });
  });

  test('a recovery that waited for a running LOOKUP still waits for the foreground', () {
    fakeAsync((async) {
      final running = Completer<DriveLookupAnswer>();
      client.lookupAnswers.add(running.future);
      answerWith({'blob-1': 'file-1'});
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 14)));
      unawaited(lookup.ensure(emailKey));
      async.elapse(const Duration(seconds: 1));

      // Hidden while the recovery waits for that LOOKUP, which the cut ends with no answer.
      final away = background = Completer<void>();
      running.complete(const DriveLookupAnswered({}, {'x': DriveLookupGap.timeout}));
      async.flushMicrotasks();
      expect(client.lookedUp, hasLength(1));
      expect(stored(), isA<BlobNotConfirmedResult>());

      away.complete();
      async.flushMicrotasks();
      expect(client.lookedUp, hasLength(2));
      expect(stored(), isA<BlobFoundResult>());
    });
  });

  test('leaving the view during a running LOOKUP ends the recovery without an error', () {
    fakeAsync((async) {
      final logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      final running = Completer<DriveLookupAnswer>();
      client.lookupAnswers.add(running.future);
      scheduleAt(DateTime.now().subtract(const Duration(seconds: 14)));
      unawaited(lookup.ensure(emailKey));
      async.elapse(const Duration(seconds: 1));

      container.dispose();
      running.complete(const DriveLookupAnswered({}, {'x': DriveLookupGap.stopped}));
      async.flushMicrotasks();

      expect(logHandler.errorRecords, isEmpty);
    });
  });

  test('a failed recovery LOOKUP keeps no answer asked before the unknown outcome fresh', () {
    fakeAsync((async) {
      final dispatchedAt = DateTime.now().subtract(const Duration(seconds: 20));
      // Another file's recovery LOOKUP answered while blob-1 was still uploading.
      results.writeLookup(
        EmailResultsScope(accountId: account.accountId, emailKey: emailKey, generation: results.generation),
        LookupAnswerBatch(
          fileIdByBlobId: const {'blob-2': null},
          startedAt: dispatchedAt.add(const Duration(seconds: 1)),
          answeredAt: dispatchedAt.add(const Duration(seconds: 2)),
          savingBlobIds: const {'blob-1'},
        ),
      );
      answerWith(const {}, empty: true);
      scheduleAt(dispatchedAt);

      async.elapse(const Duration(seconds: 1));

      expect(stored(), isNull);
      expect(results.isLookupFresh(emailKey, DateTime.now()), isFalse);
    });
  });
}
