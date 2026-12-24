import 'dart:async';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_token_lease.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/usecase/workplace_call.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final sessionProvider = driveSaveSessionProvider(key);
  final progressProvider = driveSaveProgressProvider(key);
  final first = makeSaveTarget(account, 'a');
  final batch = [first, makeSaveTarget(account, 'b'), makeSaveTarget(account, 'c')];
  final extra = makeSaveTarget(account, 'extra');
  final other = makeSaveTarget(account, 'other', emailId: 'email-2');
  const saved = DriveUploadSaved(DriveStoredFile(fileId: 'file'));

  late ProviderContainer container;
  late _RecordingDriveClient client;
  late _RecordingSessionRunner runner;
  late DriveSaveSession session;
  late SaveToDriveAvailability availability;

  setUp(() {
    client = _RecordingDriveClient();
    runner = _RecordingSessionRunner();
    availability = SaveToDriveAvailability(
      account: account,
      platformUrl: Uri.https('drive.example.com'),
      unsupported: const {},
    );
    container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(runner),
      blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      saveToDriveAvailabilityProvider.overrideWith((_) => availability),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.show(first.emailKey);
    results.show(other.emailKey);
    container.listen(sessionProvider, (_, _) {});
    session = container.read(sessionProvider.notifier);
  });

  Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);

  Future<void> pumpToastApp(WidgetTester tester) async {
    Get.put(AppToast());
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
    addTearDown(Get.reset);
    await tester.pumpWidget(GetMaterialApp(
      localizationsDelegates: const [AppLocalizationsDelegate()],
      builder: FlutterSmartDialog.init(),
      home: const SizedBox.shrink(),
    ));
    await tester.pumpAndSettle();
  }

  test('a save during Stop stays idle and can be retried after the run', () async {
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = pending.future;
    client.outcomes['extra'] = Future.value(saved);
    session.save(batch);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a']);

    session.stop(first.emailKey);
    expect(client.cancelSignal!.isCancelled, isTrue);
    session.saveOne(extra);
    expect(container.read(sessionProvider), {first.blobKey: BlobActivity.saving});

    pending.complete(const DriveUploadNotSaved(DriveNotSavedReason.stopped));
    await flushSaveQueue();
    expect(container.read(sessionProvider), isEmpty);
    expect(container.read(progressProvider), isEmpty);
    expect(client.uploadedBlobIds, ['a']);

    session.saveOne(extra);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a', 'extra']);
    expect(container.read(sessionProvider), isEmpty);
  });

  test('Stop releases a save waiting on a shared LOOKUP', () async {
    final lookups = driveLookupSessionProvider(key);
    container.listen(lookups, (_, _) {});
    container.read(lookups.notifier).register(DriveLookupTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: first.emailId,
      blobIds: [first.attachment.blobId!],
    ));
    client.lookupAnswers.add(Completer<DriveLookupAnswer>().future);
    client.outcomes['other'] = Future.value(saved);

    session.saveOne(first);
    await flushSaveQueue();
    expect(client.lookedUp, hasLength(1));
    expect(client.uploadedBlobIds, isEmpty);
    expect(container.read(sessionProvider), {first.blobKey: BlobActivity.queued});

    session.stop(first.emailKey);
    await flushSaveQueue();
    expect(container.read(sessionProvider), isEmpty);
    expect(container.read(progressProvider), isEmpty);
    expect(container.read(lookups), contains(first.blobKey));

    session.saveOne(other);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['other']);
    expect(container.read(progressProvider), isEmpty);
  });

  test('Stop during a recovery wait starts no LOOKUP', () async {
    final lookups = driveLookupSessionProvider(key);
    container.listen(lookups, (_, _) {});
    container.read(lookups.notifier)
      ..register(DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: first.emailId,
        blobIds: [first.attachment.blobId!],
      ))
      ..scheduleRecovery(account.accountId, first.emailKey, 'a', DateTime.now());
    client.lookupAnswers.add(Completer<DriveLookupAnswer>().future);

    session.saveOne(first);
    await flushSaveQueue();
    session.stop(first.emailKey);
    await flushSaveQueue();

    expect(client.lookedUp, isEmpty);
    expect(container.read(lookups), isEmpty);
    expect(container.read(sessionProvider), isEmpty);
  });

  test('each email run shares one Workplace access mode across its uploads', () async {
    final lastUpload = Completer<DriveUploadOutcome>();
    client.outcomes.addAll({
      'a': Future.value(saved),
      'b': Future.value(saved),
      'c': lastUpload.future,
      'other': Future.value(saved),
    });
    session.save([...batch, other]);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['a', 'b', 'c']);
    expect(runner.calls, 1);
    final firstMode = runner.accessModes.single;
    expect(client.accessModes, everyElement(same(firstMode)));

    lastUpload.complete(saved);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['a', 'b', 'c', 'other']);
    expect(runner.calls, 2);
    expect(client.accessModes.last, same(runner.accessModes.last));
    expect(client.accessModes.last, isNot(same(firstMode)));
  });

  test('a run keeps its Workplace address when a new one arrives', () async {
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = pending.future;
    client.outcomes['b'] = Future.value(saved);
    session.save(batch.take(2).toList());
    await flushSaveQueue();

    availability = SaveToDriveAvailability(
      account: account,
      platformUrl: Uri.https('other-drive.example.com'),
      unsupported: const {},
    );
    container.invalidate(saveToDriveAvailabilityProvider);
    pending.complete(saved);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['a', 'b']);
    expect(client.platformUrls, everyElement(Uri.https('drive.example.com')));
  });

  test('turning Save to Drive off during a run starts no other upload', () async {
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = pending.future;
    client.outcomes['b'] = Future.value(saved);
    session.save(batch.take(2).toList());
    await flushSaveQueue();

    availability = SaveToDriveAvailability.empty;
    container.invalidate(saveToDriveAvailabilityProvider);
    pending.complete(saved);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['a']);
    expect(container.read(sessionProvider), isEmpty);
  });

  testWidgets('Organize opens the Drive the run saved to when a new address arrives', (tester) async {
    Get.put(AppToast());
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
    addTearDown(Get.reset);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Overlay(initialEntries: [
        OverlayEntry(
          builder: (_) => const GetMaterialApp(
            localizationsDelegates: [AppLocalizationsDelegate()],
            home: SizedBox(),
          ),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = pending.future;
    session.saveOne(first);
    await tester.pump();
    availability = SaveToDriveAvailability(
      account: account,
      platformUrl: Uri.https('other-drive.example.com'),
      unsupported: const {},
    );
    container.invalidate(saveToDriveAvailabilityProvider);
    pending.complete(saved);
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();

    expect(runner.platformUrls, everyElement(Uri.https('drive.example.com')));
    expect(client.moveConfigs, hasLength(1));
    container.dispose();
    await tester.pump(const Duration(seconds: 9)); // the pill toast's own timer
  });

  testWidgets('Organize is not offered once Save to Drive is turned off', (tester) async {
    await pumpToastApp(tester);
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = pending.future;
    session.saveOne(first);
    await tester.pump();
    availability = SaveToDriveAvailability.empty;
    container.invalidate(saveToDriveAvailabilityProvider);
    pending.complete(saved);
    await tester.pumpAndSettle();

    expect(find.text(AppLocalizations().savedToTwakeDrive), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    container.dispose();
    await tester.pump(const Duration(seconds: 3)); // the toast's own timer
  });

  testWidgets('a failed Workplace session leaves all files idle and reports unreachable', (tester) async {
    await pumpToastApp(tester);

    runner.failure = StateError('Could not open a Workplace session');
    session.save(batch);
    expect(container.read(sessionProvider), {
      for (final target in batch) target.blobKey: BlobActivity.queued,
    });
    await tester.pumpAndSettle();
    expect(runner.calls, 1);
    expect(client.uploadedBlobIds, isEmpty);
    expect(container.read(sessionProvider), isEmpty);
    expect(container.read(progressProvider), isEmpty);
    expect(find.text(AppLocalizations().couldNotReachDrive), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}

class _RecordingSessionRunner extends FakeWorkplaceAccessModeRunner {
  final accessModes = <WorkplaceAccessMode>[];
  final platformUrls = <Uri>[];
  int calls = 0;
  StateError? failure;

  /// A new bearer mode per call, so a test can tell one call's mode from the next.
  @override
  Future<T> run<T>(Uri platformUrl, WorkplaceCall<T> workplaceCall) async {
    calls++;
    platformUrls.add(platformUrl);
    if (failure case final error?) throw error;
    final accessMode = BearerTokenAccessMode(DriveTokenLease(
      'token-$calls',
      generation: 0,
      ensureCurrent: (_) {},
      renewer: (refusedToken) async => refusedToken,
    ));
    accessModes.add(accessMode);
    return workplaceCall(accessMode);
  }
}

class _RecordingDriveClient extends FakeDriveIntentClient {
  final accessModes = <WorkplaceAccessMode>[];
  final platformUrls = <Uri>[];

  @override
  Future<DriveUploadOutcome> upload(
    WorkplaceAccessMode accessMode,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) {
    accessModes.add(accessMode);
    platformUrls.add(platformUrl);
    return super.upload(accessMode, platformUrl, request, cancel: cancel);
  }
}
