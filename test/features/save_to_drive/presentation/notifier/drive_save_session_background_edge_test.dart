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
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/ios_background_task_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final changeState = binding.handleAppLifecycleStateChanged;
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final key = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final saveProvider = driveSaveSessionProvider(key);
  final progressProvider = driveSaveProgressProvider(key);
  final lookupProvider = driveLookupSessionProvider(key);
  final first = makeSaveTarget(account, 'a');
  final second = makeSaveTarget(account, 'b');
  const noAnswer = DriveLookupAnswered({}, {});
  late FakeDriveIntentClient client;
  late _ExpiringBackgroundTask background;

  setUp(() {
    client = FakeDriveIntentClient();
    background = _ExpiringBackgroundTask();
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
      iosBackgroundTaskProvider.overrideWithValue(background),
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
        account: account, platformUrl: Uri.https('drive.example.com'), unsupported: const {},
      )),
    ]);
    container.read(activeAccountProvider.notifier).applySession(account.session);
    container.read(saveToDriveResultsProvider.notifier).show(first.emailKey);
    container.listen(saveProvider, (_, _) {});
    container.listen(lookupProvider, (_, _) {});
    return container;
  }

  BlobDriveResult? resultOf(ProviderContainer container, String blobId) =>
      container.read(saveToDriveResultsProvider.notifier).resultOf(first.emailKey, blobId);

  void registerLookup(ProviderContainer container) {
    container.read(lookupProvider.notifier).register(DriveLookupTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: first.emailId,
      blobIds: [first.attachment.blobId!, second.attachment.blobId!],
    ));
  }

  void hide() {
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.hidden);
  }

  void resume() {
    changeState(AppLifecycleState.inactive);
    changeState(AppLifecycleState.resumed);
  }

  testWidgets('Stop ends a foreground wait at once and resuming adds no second toast', (tester) async {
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
    changeState(AppLifecycleState.resumed);
    final container = createContainer();
    final session = container.read(saveProvider.notifier);
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = upload.future;
    session.save([first, second]);
    await tester.pump();
    expect(client.uploadedBlobIds, ['a']);

    hide();
    upload.complete(DriveUploadUnconfirmed(
      DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now(),
    ));
    await tester.pump();
    expect(resultOf(container, 'a'), isA<BlobNotConfirmedResult>());
    expect(container.read(saveProvider), {second.blobKey: BlobActivity.queued});
    expect(container.read(progressProvider), {
      first.emailKey: const SaveQueueProgress(done: 1, total: 2),
    });

    session.stop(first.emailKey);
    await tester.pump();
    expect(binding.lifecycleState, AppLifecycleState.hidden);
    expect(container.read(progressProvider), isEmpty);
    expect(container.read(saveProvider), isEmpty);

    resume();
    await tester.pump();
    expect(client.uploadedBlobIds, ['a']);
    expect(find.byType(ToastCard), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    container.dispose();
  });

  testWidgets('expiry during the previous recovery looks up the expired file without reuploading', (tester) async {
    changeState(AppLifecycleState.resumed);
    final container = createContainer();
    registerLookup(container);
    final firstRecovery = Completer<DriveLookupAnswer>();
    client.lookupAnswers.addAll([Future.value(noAnswer), firstRecovery.future, Future.value(noAnswer)]);
    final firstUpload = Completer<DriveUploadOutcome>();
    final secondUpload = Completer<DriveUploadOutcome>();
    client.outcomes.addAll({'a': firstUpload.future, 'b': secondUpload.future});
    container.read(saveProvider.notifier).save([first, second]);
    await tester.pump();

    hide();
    firstUpload.complete(DriveUploadUnconfirmed(
      DriveUnconfirmedReason.timeout, dispatchedAt: DateTime.now(),
    ));
    await tester.pump(DriveLookupSession.recoveryDelay);
    await tester.pump(DriveLookupSession.recoveryDelay);
    expect(client.lookedUp, hasLength(1));
    expect(client.uploadedBlobIds, ['a']);

    resume();
    await tester.pump();
    expect(client.lookedUp, hasLength(2));
    expect(client.uploadedBlobIds, ['a', 'b']);
    final expiredSignal = client.cancelSignal!;
    hide();
    background.expire();
    expect(expiredSignal.isCancelled, isTrue);
    secondUpload.complete(DriveUploadUnconfirmed(
      DriveUnconfirmedReason.stopped, dispatchedAt: DateTime.now(),
    ));
    await tester.pump();
    expect(resultOf(container, 'b'), isA<BlobNotConfirmedResult>());
    final lookup = container.read(lookupProvider.notifier);
    expect(lookup.recoveryOf(second.blobKey), isNotNull);
    await tester.pump(DriveLookupSession.recoveryDelay);
    expect(client.lookedUp, hasLength(2));

    firstRecovery.complete(noAnswer);
    await tester.pump();
    expect(client.lookedUp, hasLength(2));

    resume();
    await tester.pump();
    expect(client.lookedUp, hasLength(3));
    expect(client.lookedUp.last.map((reference) => reference.blobId), contains('b'));
    expect(lookup.recoveryOf(second.blobKey), isNull);
    expect(container.read(progressProvider), isEmpty);
    expect(client.uploadedBlobIds, ['a', 'b']);
    container.dispose();
  });

  testWidgets('Save after relaunch finds the blob in Drive and skips upload', (tester) async {
    changeState(AppLifecycleState.resumed);
    final beforeKill = createContainer();
    final interruptedUpload = Completer<DriveUploadOutcome>();
    client.outcomes['a'] = interruptedUpload.future;
    beforeKill.read(saveProvider.notifier).saveOne(first);
    await tester.pump();
    expect(client.uploadedBlobIds, ['a']);
    final interruptedSignal = client.cancelSignal!;

    beforeKill.dispose();
    expect(interruptedSignal.isCancelled, isTrue);
    interruptedUpload.complete(const DriveUploadNotSaved(DriveNotSavedReason.cancelled));
    await tester.pump();

    client = FakeDriveIntentClient()
      ..lookupAnswers.add(Future.value(DriveLookupAnswered({
        '${first.emailKey}:a': 'stored-before-kill',
      }, const {})));
    final relaunched = createContainer();
    registerLookup(relaunched);
    expect(resultOf(relaunched, 'a'), isNull);
    expect(client.lookedUp, isEmpty);

    relaunched.read(saveProvider.notifier).saveOne(first);
    await tester.pump();

    expect(client.lookedUp.single.map((reference) => reference.blobId), contains('a'));
    expect(client.uploadedBlobIds, isEmpty);
    expect(resultOf(relaunched, 'a'), isA<BlobFoundResult>()
        .having((result) => result.showsSaved, 'showsSaved', isTrue)
        .having((result) => result.fileId, 'fileId', 'stored-before-kill'));
    expect(relaunched.read(progressProvider), isEmpty);
    relaunched.dispose();
  });
}

class _ExpiringBackgroundTask extends IosBackgroundTask {
  void Function()? _onExpire;

  void expire() => _onExpire!();

  @override
  Future<T> run<T>(
    Future<T> Function() body, {
    required void Function() onExpire,
  }) async {
    _onExpire = onExpire;
    try {
      return await body();
    } finally {
      _onExpire = null;
    }
  }
}
