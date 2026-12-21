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
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final sessionProvider = driveSaveSessionProvider(key);
  final progressProvider = driveSaveProgressProvider(key);
  final first = makeSaveTarget(account, 'a');
  final second = makeSaveTarget(account, 'b');
  final third = makeSaveTarget(account, 'c');
  final other = makeSaveTarget(account, 'd', emailId: 'email-2');
  final otherLast = makeSaveTarget(account, 'e', emailId: 'email-2');
  const saved = DriveUploadSaved(DriveStoredFile(fileId: 'file'));
  const stopped = DriveUploadNotSaved(DriveNotSavedReason.stopped);
  final l = AppLocalizations();
  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late FakeUnauthenticatedBlobAccessApi blobAccess;
  late DriveSaveSession session;
  late ProviderSubscription<Map<String, BlobActivity>> subscription;
  setUp(() {
    client = FakeDriveIntentClient();
    blobAccess = FakeUnauthenticatedBlobAccessApi();
    container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      blobAccessOverride(blobAccess),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
        account: account, platformUrl: Uri.https('drive.example.com'), unsupported: const {},
      )),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.show(first.emailKey);
    results.show(other.emailKey);
    subscription = container.listen(sessionProvider, (_, _) {});
    session = container.read(sessionProvider.notifier);
  });
  tearDown(() async {
    await ToastView.dismiss();
    Get.reset();
  });
  // Disposed inside the test so the results store's eviction timer does not outlive it.
  void savingTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      container.dispose();
      await tester.pump(const Duration(seconds: 9)); // a toast's own timer
    });
  }

  Map<String, BlobActivity> activity() => container.read(sessionProvider);
  Map<String, SaveQueueProgress> progress() => container.read(progressProvider);
  SaveQueueProgress step(int done, int total) => SaveQueueProgress(done: done, total: total);
  BlobDriveResult? resultOf(SaveToDriveTarget target) => container
      .read(saveToDriveResultsProvider.notifier)
      .resultOf(target.emailKey, target.attachment.blobId!.value);
  Completer<DriveUploadOutcome> holdUpload(SaveToDriveTarget target) {
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes[target.attachment.blobId!.value] = pending.future;
    return pending;
  }
  void uploadResult(SaveToDriveTarget target, [DriveUploadOutcome outcome = saved]) {
    client.outcomes[target.attachment.blobId!.value] = Future.value(outcome);
  }
  Future<void> host(WidgetTester tester) async {
    Get.put(AppToast());
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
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
  Future<void> expectToast(WidgetTester tester, String message) async {
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  }

  savingTest('saves three files in FIFO order and publishes every progress step', (tester) async {
    await host(tester);
    final uploads = [for (final target in [first, second, third]) holdUpload(target)];
    final events = <SaveQueueProgress?>[];
    container.listen(progressProvider, (_, next) => events.add(next[first.emailKey]));
    session.save([first, second, third]);
    for (var index = 0; index < uploads.length; index++) {
      await tester.pump(Duration.zero);
      expect(client.uploadedBlobIds, ['a', 'b', 'c'].take(index + 1).toList());
      expect(progress(), {first.emailKey: step(index, 3)});
      expect(find.byType(ToastCard), findsNothing);
      uploads[index].complete(saved);
    }
    await tester.pump(Duration.zero);
    expect(events, [step(0, 3), step(1, 3), step(2, 3), step(3, 3), null]);
    await expectToast(tester, l.savedToTwakeDrive);
  });

  savingTest('the second email stays at 0/2 until the first email finishes', (tester) async {
    await host(tester);
    final firstUpload = holdUpload(first);
    final secondUpload = holdUpload(second);
    final otherUpload = holdUpload(other);
    uploadResult(otherLast);
    session.save([first, second, other, otherLast]);
    await tester.pump(Duration.zero);
    expect(progress(), {first.emailKey: step(0, 2), other.emailKey: step(0, 2)});
    expect(client.uploadedBlobIds, ['a']);
    firstUpload.complete(saved);
    await tester.pump(Duration.zero);
    expect(progress(), {first.emailKey: step(1, 2), other.emailKey: step(0, 2)});
    expect(client.uploadedBlobIds, ['a', 'b']);
    secondUpload.complete(saved);
    await tester.pump(Duration.zero);
    expect(progress(), {other.emailKey: step(0, 2)});
    expect(client.uploadedBlobIds, ['a', 'b', 'd']);
    await expectToast(tester, l.savedToTwakeDrive);
    otherUpload.complete(saved);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a', 'b', 'd', 'e']);
    await expectToast(tester, l.savedToTwakeDrive);
  });

  test('mints a blob URL only when the file gets its turn', () async {
    final pending = holdUpload(first);
    uploadResult(second);
    session.save([first, second]);
    await Future<void>.delayed(Duration.zero);
    expect(blobAccess.mintedBlobIds, [Id('a')]);
    expect(activity(), {first.blobKey: BlobActivity.saving, second.blobKey: BlobActivity.queued});
    pending.complete(saved);
    await Future<void>.delayed(Duration.zero);
    expect(blobAccess.mintedBlobIds, [Id('a'), Id('b')]);
  });

  test('ignores taps on saving, queued and already-saved files', () async {
    Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);
    uploadResult(third);
    session.saveOne(third);
    await flushSaveQueue();
    expect(resultOf(third), isA<BlobSavedResult>());
    final pending = holdUpload(first);
    uploadResult(second);
    session.save([first, second]);
    await flushSaveQueue();
    expect(activity(), {first.blobKey: BlobActivity.saving, second.blobKey: BlobActivity.queued});
    session.saveOne(first);
    session.saveOne(second);
    session.saveOne(third);
    expect(progress(), {first.emailKey: step(0, 2)});
    pending.complete(saved);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['c', 'a', 'b']);
  });

  savingTest('files added in flight increase total and share one run toast', (tester) async {
    await host(tester);
    final pending = holdUpload(first);
    uploadResult(second, const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    session.saveOne(first);
    await tester.pump(Duration.zero);
    expect(progress(), {first.emailKey: step(0, 1)});
    session.save([second]);
    expect(progress(), {first.emailKey: step(0, 2)});
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a']);
    pending.complete(saved);
    await expectToast(tester, '${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}');
  });

  savingTest('stopping the running queue cuts upload and reports counts only', (tester) async {
    await host(tester);
    final pending = holdUpload(first);
    session.save([first, second, third]);
    await tester.pump(Duration.zero);
    final signal = client.cancelSignal!;
    session.stop(first.emailKey);
    expect(signal.isCancelled, isTrue);
    expect(activity(), {first.blobKey: BlobActivity.saving});
    pending.complete(stopped);
    await tester.pump(Duration.zero);
    expect(activity(), isEmpty);
    expect(progress(), isEmpty);
    expect(client.uploadedBlobIds, ['a']);
    await expectToast(tester, l.saveRunNotSaved(3));
  });

  savingTest('stopping a waiting queue removes it silently', (tester) async {
    await host(tester);
    final pending = holdUpload(first);
    session.save([first, other, otherLast]);
    await tester.pump(Duration.zero);
    session.stop(other.emailKey);
    expect(client.cancelSignal!.isCancelled, isFalse);
    expect(activity(), {first.blobKey: BlobActivity.saving});
    expect(progress(), {first.emailKey: step(0, 1)});
    await tester.pumpAndSettle();
    expect(find.byType(ToastCard), findsNothing);
    pending.complete(saved);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a']);
    await expectToast(tester, l.savedToTwakeDrive);
  });

  savingTest('stopping during the LOOKUP counts the waiting file as not saved', (tester) async {
    await host(tester);
    final lookup = driveLookupSessionProvider(key);
    container.listen(lookup, (_, _) {});
    container.read(lookup.notifier).register(DriveLookupTarget(
      session: account.session, accountId: account.accountId, emailId: first.emailId,
      blobIds: [first.attachment.blobId!],
    ));
    client.lookupAnswers.add(Completer<DriveLookupAnswer>().future);
    session.saveOne(first);
    await tester.pump(Duration.zero);
    session.stop(first.emailKey);
    expect(client.uploadedBlobIds, isEmpty);
    await expectToast(tester, l.saveRunNotSaved(1));
  });

  Future<void> expectFatalStop(WidgetTester tester, DriveNotSavedReason reason, String cause) async {
    uploadResult(first);
    uploadResult(second, DriveUploadNotSaved(reason));
    session.save([first, second, third, other]);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(activity(), isEmpty);
    expect(progress(), isEmpty);
    await expectToast(tester, '${l.saveRunSaved(1)}, ${l.saveRunNotSaved(2)}. $cause');
  }

  savingTest('full Drive ends the run and discards waiting queues', (tester) async {
    await host(tester);
    await expectFatalStop(tester, DriveNotSavedReason.quotaExceeded, l.yourDriveIsFull);
  });

  savingTest('forbidden and unsupported end the run and discard waiting queues', (tester) async {
    await host(tester);
    await expectFatalStop(tester, DriveNotSavedReason.forbidden, l.driveAccessDenied);
    expect(container.read(saveToDriveSupportProvider), isEmpty);
    client.requests.clear();
    container.invalidate(saveToDriveResultsProvider);
    container.read(saveToDriveResultsProvider.notifier).show(first.emailKey);
    await expectFatalStop(tester, DriveNotSavedReason.unsupported, l.saveToDriveNotAvailable);
    expect(
      container.read(saveToDriveSupportProvider),
      {WorkplaceAction.upload, WorkplaceAction.lookup},
    );
  });

  savingTest('an upload error allows the next file to save', (tester) async {
    await host(tester);
    uploadResult(first, const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    uploadResult(second);
    session.save([first, second]);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['a', 'b']);
    await expectToast(tester, '${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}');
  });

  savingTest('LOOKUP hits do not count and an all-skipped run has no toast', (tester) async {
    await host(tester);
    final lookup = driveLookupSessionProvider(key);
    container.listen(lookup, (_, _) {});
    for (final target in [first, other]) {
      final blobId = target.attachment.blobId!;
      container.read(lookup.notifier).register(DriveLookupTarget(
        session: account.session, accountId: account.accountId, emailId: target.emailId,
        blobIds: [blobId],
      ));
      client.lookupAnswers.add(Future.value(DriveLookupAnswered({
        '${target.emailKey}:${blobId.value}': 'existing-file',
      }, const {})));
    }
    uploadResult(second);
    uploadResult(third, const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    session.save([first, second, third]);
    await tester.pump(Duration.zero);
    expect(client.uploadedBlobIds, ['b', 'c']);
    expect(resultOf(first), isA<BlobFoundResult>());
    await expectToast(tester, '${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}');
    session.save([other]);
    await tester.pumpAndSettle();
    expect(client.uploadedBlobIds, ['b', 'c']);
    expect(resultOf(other), isA<BlobFoundResult>());
    expect(activity(), isEmpty);
    expect(find.byType(ToastCard), findsNothing);
  });

  savingTest('leaving cuts the upload silently and keeps the finished result', (tester) async {
    await host(tester);
    uploadResult(first);
    final pending = holdUpload(second);
    session.save([first, second, third]);
    await tester.pump(Duration.zero);
    final finished = resultOf(first);
    expect(finished, isA<BlobSavedResult>());
    final signal = client.cancelSignal!;
    subscription.close();
    await tester.pump(Duration.zero);
    expect(signal.isCancelled, isTrue);
    pending.complete(stopped);
    await tester.pump(Duration.zero);
    expect(resultOf(first), same(finished));
    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(container.exists(sessionProvider), isFalse);
    expect(find.byType(ToastCard), findsNothing);
  });
}
