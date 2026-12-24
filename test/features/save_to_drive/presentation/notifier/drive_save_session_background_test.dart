import 'dart:async';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/platform/ios_background_task.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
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
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final saveProvider = driveSaveSessionProvider(key);
  final progressProvider = driveSaveProgressProvider(key);
  final lookupProvider = driveLookupSessionProvider(key);
  final first = makeSaveTarget(account, 'a');
  final second = makeSaveTarget(account, 'b');
  const saved = DriveUploadSaved(DriveStoredFile(fileId: 'file'));
  const stopped = DriveUploadNotSaved(DriveNotSavedReason.stopped);
  late ProviderContainer container;
  late _CancellableUploadClient client;
  late _ExpiringBackgroundTask background;
  late DriveSaveSession session;
  late Completer<void> foreground;
  late int gateCalls;

  setUp(() {
    client = _CancellableUploadClient()..outcomes['b'] = Future.value(saved);
    background = _ExpiringBackgroundTask();
    foreground = Completer<void>.sync();
    gateCalls = 0;
    container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      iosBackgroundTaskProvider.overrideWithValue(background),
      foregroundGateProvider.overrideWithValue((cancelled) {
        gateCalls++;
        return Future.any([foreground.future, cancelled]);
      }),
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
        account: account, platformUrl: Uri.https('drive.example.com'), unsupported: const {},
      )),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    container.read(saveToDriveResultsProvider.notifier).show(first.emailKey);
    container.listen(saveProvider, (_, _) {});
    container.listen(lookupProvider, (_, _) {});
    session = container.read(saveProvider.notifier);
  });

  Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);

  test('Stop after a file ended leaves that file signal alone', () async {
    client.outcomes['a'] = Future.value(saved);
    client.outcomes['b'] = Completer<DriveUploadOutcome>().future;
    session.save([first, second]);
    await flushSaveQueue();
    expect(client.fileSignals, hasLength(2));

    session.stop(first.emailKey);
    expect(client.fileSignals.last.isCancelled, isTrue);
    expect(client.fileSignals.first.isCancelled, isFalse);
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

  for (final dispatched in [true, false]) {
    final phase = dispatched ? 'after dispatch' : 'before dispatch';
    savingTest('expiry $phase records the outcome and waits for foreground', (tester) async {
      await host(tester);
      final nextUpload = Completer<DriveUploadOutcome>();
      client.outcomes['b'] = nextUpload.future;
      final dispatchedAt = DateTime.now();
      client.firstCancellationOutcome = dispatched
          ? DriveUploadUnconfirmed(DriveUnconfirmedReason.stopped, dispatchedAt: dispatchedAt)
          : stopped;
      session.save([first, second]);
      await tester.pump(Duration.zero);
      expect(client.uploadedBlobIds, ['a']);
      final expiredSignal = client.fileSignals.single;
      expect(expiredSignal.isCancelled, isFalse);
      expect(gateCalls, 0);

      background.expire();
      expect(expiredSignal.isCancelled, isTrue);
      await tester.pump(Duration.zero);
      expect(client.uploadedBlobIds, ['a']);
      expect(gateCalls, 1);
      final recovery = container.read(lookupProvider.notifier).recoveryOf(first.blobKey);
      if (dispatched) {
        expect(firstResult(), isA<BlobNotConfirmedResult>()
            .having((result) => result.dispatchedAt, 'dispatchedAt', dispatchedAt));
        expect(recovery, isNotNull);
      } else {
        expect(firstResult(), isNull);
        expect(recovery, isNull);
      }

      foreground.complete();
      await tester.pump(Duration.zero);
      expect(client.uploadedBlobIds, ['a', 'b']);
      expect(background.runs, 2);
      expect(client.fileSignals.last, isNot(same(expiredSignal)));
      expect(client.fileSignals.last.isCancelled, isFalse);

      nextUpload.complete(saved);
      await tester.pumpAndSettle();
      expect(container.read(progressProvider), isEmpty);

      final l = AppLocalizations();
      final counts = dispatched
          ? '${l.saveRunNotConfirmed(1)}. ${l.couldNotConfirmTheSave}'
          : '${l.saveRunNotSaved(1)}. ${l.couldNotReachDrive}';
      expect(find.text('${l.saveRunSaved(1)}, $counts'), findsOneWidget);
      container.dispose();
      await tester.pump(const Duration(seconds: 10));
    });
  }

  savingTest('a single file that expires before dispatch says Drive could not be reached', (tester) async {
    await host(tester);
    client.firstCancellationOutcome = stopped;
    session.saveOne(first);
    await tester.pump(Duration.zero);

    background.expire();
    await tester.pump(Duration.zero);
    foreground.complete();
    await tester.pumpAndSettle();

    expect(find.text(AppLocalizations().couldNotReachDrive), findsOneWidget);
  });

  test('an upload timeout waits for foreground without background expiry', () async {
    client.outcomes['a'] = Future.value(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now()),
    );
    session.save([first, second]);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a']);
    expect(client.fileSignals.single.isCancelled, isFalse);
    expect(gateCalls, 1);

    foreground.complete();
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(container.read(progressProvider), isEmpty);
  });

  test('normal saves continue without consulting the foreground gate', () async {
    foreground.complete();
    client.outcomes['a'] = Future.value(saved);
    session.save([first, second]);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(background.runs, 2);
    expect(gateCalls, 0);
    expect(container.read(progressProvider), isEmpty);
  });

  test('Stop releases a queue waiting for foreground', () async {
    client.outcomes['a'] = Future.value(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now()),
    );
    session.save([first, second]);
    await flushSaveQueue();
    expect(gateCalls, 1);
    expect(container.read(progressProvider), contains(first.emailKey));

    session.stop(first.emailKey);
    await flushSaveQueue();
    expect(foreground.isCompleted, isFalse);
    expect(container.read(progressProvider), isEmpty);
    expect(container.read(saveProvider), isEmpty);
    expect(client.uploadedBlobIds, ['a']);

    foreground.complete();
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a']);
  });

  test('queue Stop synchronously cancels the in-flight file signal', () async {
    client.firstCancellationOutcome = stopped;
    session.save([first, second]);
    await flushSaveQueue();
    final fileSignal = client.fileSignals.single;
    var notified = false;
    fileSignal.onCancel(() => notified = true);

    session.stop(first.emailKey);
    expect(fileSignal.isCancelled, isTrue);
    expect(notified, isTrue);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a']);
    expect(container.read(progressProvider), isEmpty);
  });
}

class _ExpiringBackgroundTask extends IosBackgroundTask {
  int runs = 0;
  void Function()? _onExpire;

  void expire() => _onExpire!();

  @override
  Future<T> run<T>(
    Future<T> Function() body, {
    required void Function() onExpire,
  }) async {
    runs++;
    _onExpire = onExpire;
    try {
      return await body();
    } finally {
      _onExpire = null;
    }
  }
}

class _CancellableUploadClient extends FakeDriveIntentClient {
  final fileSignals = <DriveIntentCancelSignal>[];
  DriveUploadOutcome? firstCancellationOutcome;

  @override
  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) {
    final signal = cancel!;
    fileSignals.add(signal);
    final outcome = firstCancellationOutcome;
    if (fileSignals.length == 1 && outcome != null) {
      outcomes[request.reference.blobId] = signal.whenCancelled.then((_) => outcome);
    }
    return super.upload(session, platformUrl, request, cancel: cancel);
  }
}
