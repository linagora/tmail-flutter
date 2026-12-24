import 'dart:async';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/platform/ios_background_task.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/foreground_gate_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/ios_background_task_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final sessionProvider = driveSaveSessionProvider(key);
  final lookupProvider = driveLookupSessionProvider(key);
  final progressProvider = driveSaveProgressProvider(key);
  final first = makeSaveTarget(account, 'a');
  final second = makeSaveTarget(account, 'b');
  const saved = DriveUploadSaved(DriveStoredFile(fileId: 'file'));
  final l = AppLocalizations();

  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late _FailingOnceRunner runner;
  late DriveSaveSession session;
  late DriveLookupSession lookup;
  late Completer<void> foreground;
  late bool backgrounded;
  late int gateCalls;
  late int watchStarts;
  late int watchStops;
  late void Function() afterUpload;

  setUp(() {
    client = FakeDriveIntentClient();
    runner = _FailingOnceRunner();
    foreground = Completer<void>.sync();
    backgrounded = false;
    gateCalls = 0;
    watchStarts = 0;
    watchStops = 0;
    afterUpload = () {};
    container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(runner),
      blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
        account: account, platformUrl: Uri.https('drive.example.com'), unsupported: const {},
      )),
      iosBackgroundTaskProvider.overrideWithValue(_EndingBackgroundTask(() => afterUpload())),
      backgroundWatcherProvider.overrideWithValue(() {
        watchStarts++;
        return (wasBackgrounded: () => backgrounded, stop: () => watchStops++);
      }),
      foregroundGateProvider.overrideWithValue((_) {
        gateCalls++;
        return foreground.future;
      }),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    container.read(saveToDriveResultsProvider.notifier).show(first.emailKey);
    container.listen(sessionProvider, (_, _) {});
    container.listen(lookupProvider, (_, _) {});
    session = container.read(sessionProvider.notifier);
    lookup = container.read(lookupProvider.notifier);
  });

  test('every file stops its background watch', () async {
    client.outcomes['a'] = Future.value(saved);
    client.outcomes['b'] = Future.value(saved);
    session.save([first, second]);
    await Future<void>.delayed(Duration.zero);

    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(watchStarts, 2);
    expect(watchStops, 2);
  });

  BlobDriveResult? firstResult() => container.read(saveToDriveResultsProvider.notifier)
      .resultOf(first.emailKey, 'a');

  // Disposed inside the test so the results store's eviction timer does not outlive it.
  void savingTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      container.dispose();
      await tester.pump(const Duration(seconds: 9)); // a toast's own timer
    });
  }

  Future<void> host(WidgetTester tester) async {
    Get.put(AppToast());
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
    addTearDown(() async {
      await ToastView.dismiss();
      Get.reset();
    });
    // Get.overlayContext sits above every overlay entry, so a toast needs this outer Overlay.
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Overlay(initialEntries: [
        OverlayEntry(
          builder: (_) => GetMaterialApp(
            localizationsDelegates: const [AppLocalizationsDelegate()],
            builder: FlutterSmartDialog.init(),
            home: const SizedBox.shrink(),
          ),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
  }

  for (final reason in [DriveNotSavedReason.uploadError, DriveNotSavedReason.cancelled]) {
    savingTest('${reason.name} after backgrounding is not confirmed', (tester) async {
      await host(tester);
      final firstUpload = Completer<DriveUploadOutcome>();
      client.outcomes['a'] = firstUpload.future;
      client.outcomes['b'] = Future.value(saved);
      session.save([first, second]);
      await tester.pump(Duration.zero);
      expect(client.uploadedBlobIds, ['a']);

      backgrounded = true;
      final dispatchedAt = DateTime.now();
      firstUpload.complete(DriveUploadNotSaved(reason, dispatchedAt: dispatchedAt));
      await tester.pump(Duration.zero);

      expect(firstResult(), isA<BlobNotConfirmedResult>()
          .having((result) => result.dispatchedAt, 'dispatchedAt', dispatchedAt));
      expect(lookup.recoveryOf(first.blobKey), isNotNull);
      expect(gateCalls, 1);
      expect(client.uploadedBlobIds, ['a']);

      foreground.complete();
      await tester.pumpAndSettle();
      expect(client.uploadedBlobIds, ['a', 'b']);
      expect(find.text(
        '${l.saveRunSaved(1)}, ${l.saveRunNotConfirmed(1)}. ${l.couldNotConfirmTheSave}',
      ), findsOneWidget);
      container.dispose();
      await tester.pump(const Duration(seconds: 10));
    });
  }

  savingTest('a failure before the data was sent stays not saved after backgrounding', (tester) async {
    await host(tester);
    backgrounded = true;
    client.outcomes['a'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    client.outcomes['b'] = Future.value(saved);
    session.save([first, second]);
    await tester.pumpAndSettle();

    expect(firstResult(), isNull);
    expect(lookup.recoveryOf(first.blobKey), isNull);
    expect(gateCalls, 1);
    expect(client.uploadedBlobIds, ['a']);

    foreground.complete();
    await tester.pumpAndSettle();
    expect(client.uploadedBlobIds, ['a', 'b']);
    await tester.pump(const Duration(seconds: 10));
  });

  savingTest('a file failed in the background holds the next email until the app is back', (tester) async {
    await host(tester);
    backgrounded = true;
    final other = makeSaveTarget(account, 'b', emailId: 'email-2');
    client.outcomes['a'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    client.outcomes['b'] = Future.value(saved);
    session.saveOne(first);
    session.saveOne(other);
    await tester.pumpAndSettle();

    expect(gateCalls, 1);
    expect(client.uploadedBlobIds, ['a']);

    foreground.complete();
    await tester.pumpAndSettle();
    expect(client.uploadedBlobIds, ['a', 'b']);
    await tester.pump(const Duration(seconds: 10));
  });

  savingTest('a session that failed in the background holds the next email', (tester) async {
    await host(tester);
    runner.failNext = true;
    client.outcomes['b'] = Future.value(saved);
    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'b', emailId: 'email-2'));
    await tester.pumpAndSettle();
    expect(gateCalls, 1);
    expect(client.uploadedBlobIds, isEmpty);

    foreground.complete();
    await tester.pumpAndSettle();
    expect(client.uploadedBlobIds, ['b']);
    await tester.pump(const Duration(seconds: 10));
  });

  savingTest('a last file failed in the background with no other email does not wait', (tester) async {
    await host(tester);
    backgrounded = true;
    client.outcomes['a'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    session.saveOne(first);
    await tester.pumpAndSettle();

    expect(gateCalls, 0);
    expect(container.read(sessionProvider), isEmpty);
    await tester.pump(const Duration(seconds: 10));
  });

  for (final outcome in const [saved, DriveUploadSavedUnreferenced(DriveStoredFile(fileId: 'file'))]) {
    savingTest('a file saved while backgrounded (${outcome.runtimeType}) does not hold the queue', (tester) async {
      await host(tester);
      backgrounded = true;
      client.outcomes['a'] = Future.value(outcome);
      client.outcomes['b'] = Future.value(saved);
      session.save([first, second]);
      await tester.pumpAndSettle();

      expect(gateCalls, 0);
      expect(client.uploadedBlobIds, ['a', 'b']);
      await tester.pump(const Duration(seconds: 10));
    });
  }

  savingTest('hiding the app after Drive answered keeps the file not saved', (tester) async {
    await host(tester);
    afterUpload = () => backgrounded = true;
    client.outcomes['a'] = Future.value(
      DriveUploadNotSaved(DriveNotSavedReason.uploadError, dispatchedAt: DateTime.now()),
    );
    session.saveOne(first);
    await tester.pumpAndSettle();

    expect(firstResult(), isNull);
    expect(lookup.recoveryOf(first.blobKey), isNull);
    expect(gateCalls, 0);
    await tester.pump(const Duration(seconds: 10));
  });

  savingTest('quota exceeded after backgrounding is a definitive Drive-full stop', (tester) async {
    await host(tester);
    final firstUpload = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = firstUpload.future;
    session.save([first, second]);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a']);

    backgrounded = true;
    firstUpload.complete(
      DriveUploadNotSaved(DriveNotSavedReason.quotaExceeded, dispatchedAt: DateTime.now()),
    );
    await tester.pumpAndSettle();

    expect(firstResult(), isNull);
    expect(lookup.recoveryOf(first.blobKey), isNull);
    expect(gateCalls, 0);
    expect(client.uploadedBlobIds, ['a']);
    expect(container.read(sessionProvider), isEmpty);
    expect(container.read(progressProvider), isEmpty);
    expect(find.text('${l.saveRunNotSaved(2)}. ${l.yourDriveIsFull}'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  savingTest('an upload error in the foreground counts as not saved', (tester) async {
    await host(tester);
    client.outcomes['a'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    client.outcomes['b'] = Future.value(saved);
    session.save([first, second]);
    await tester.pumpAndSettle();

    expect(firstResult(), isNull);
    expect(lookup.recoveryOf(first.blobKey), isNull);
    expect(gateCalls, 0);
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(find.text(
      '${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}',
    ), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  test('a recovery LOOKUP hit restores the file once the app is back', () {
    fakeAsync((time) {
      lookup.register(DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: first.emailId,
        blobIds: [first.attachment.blobId!],
      ));
      final recoveryAnswer = Completer<DriveLookupAnswer>();
      client.lookupAnswers.addAll([
        Future.value(const DriveLookupAnswered({}, {})),
        recoveryAnswer.future,
      ]);
      client.outcomes['a'] = Future.value(DriveUploadUnconfirmed(
        DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now(),
      ));
      client.outcomes['b'] = Future.value(saved);

      session.save([first, second]);
      time.flushMicrotasks();
      expect(gateCalls, 1);
      expect(firstResult(), isA<BlobNotConfirmedResult>());
      expect(container.read(sessionProvider), {second.blobKey: BlobActivity.queued});
      expect(container.read(progressProvider), {
        first.emailKey: const SaveQueueProgress(done: 1, total: 2),
      });

      time.elapse(DriveLookupSession.recoveryDelay);
      expect(client.lookedUp, hasLength(1));
      expect(client.uploadedBlobIds, ['a']);

      foreground.complete();
      time.flushMicrotasks();
      expect(client.lookedUp, hasLength(2));
      recoveryAnswer.complete(DriveLookupAnswered({'${first.emailKey}:a': 'recovered-file'}, const {}));
      time.flushMicrotasks();

      expect(lookup.recoveryOf(first.blobKey), isNull);
      expect(firstResult(), isA<BlobFoundResult>()
          .having((result) => result.showsSaved, 'showsSaved', isTrue)
          .having((result) => result.fileId, 'fileId', 'recovered-file'));
      expect(client.uploadedBlobIds, ['a', 'b']);
    });
  });
}

class _FailingOnceRunner extends FakeWorkplaceAccessModeRunner {
  bool failNext = false;

  @override
  Future<T> runSession<T>(
    Uri platformUrl,
    BridgePolicy bridgePolicy,
    WorkplaceSessionBody<T> body,
  ) {
    if (!failNext) return super.runSession(platformUrl, bridgePolicy, body);
    failNext = false;
    return Future.error(WorkplaceTokenUnavailableException('token exchange failed'));
  }
}

class _EndingBackgroundTask extends IosBackgroundTask {
  _EndingBackgroundTask(this.afterBody);

  final void Function() afterBody;

  @override
  Future<T> run<T>(
    Future<T> Function() body, {
    required void Function() onExpire,
  }) async {
    final result = await body();
    afterBody();
    return result;
  }
}
