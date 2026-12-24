import 'dart:async';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:tmail_ui_user/features/base/urgent_exception_handler.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/main/exceptions/remote/server_exception.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:workplace/domain/usecase/workplace_call.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../recording_toast.dart';
import 'drive_save_session_fakes.dart';

class _GatedBlobAccessApi extends FakeUnauthenticatedBlobAccessApi {
  _GatedBlobAccessApi(this._gate);

  final Future<void> _gate;

  @override
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) async {
    await _gate;
    return super.mint(session, accountId, blobIds);
  }
}

class _FailingExchangeRunner extends Fake implements WorkplaceAccessModeRunner {
  @override
  Future<T> run<T>(Uri platformUrl, WorkplaceCall<T> workplaceCall) async =>
      throw WorkplaceTokenUnavailableException('token exchange failed');
}

/// Takes [E] as urgent and shows nothing, as the app does on mobile for a lost network.
class _UrgentHandler<E> implements UrgentExceptionHandler {
  final handled = <Object?>[];

  @override
  bool validateUrgentException(dynamic exception) => exception is E;

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) =>
      handled.add(failure ?? exception);
}

class _ThrowingKeywordRepository extends Fake implements EmailRepository {
  @override
  Future<void> addLabelToEmail(
    Session session,
    AccountId accountId,
    EmailId emailId,
    KeyWordIdentifier labelKeyword,
  ) =>
      throw StateError('keyword repository');
}

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final scopeKey = DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1');
  final sessionProvider = driveSaveSessionProvider(scopeKey);
  final first = makeSaveTarget(account, 'blob-1');

  late RecordingToast toast;
  late FakeDriveIntentClient client;
  late FakeUnauthenticatedBlobAccessApi blobAccess;
  late ProviderSubscription<Object?> view;
  ProviderContainer? openContainer;

  setUp(() {
    toast = RecordingToast();
    Get.put<AppToast>(toast);
    Get.put(ImagePaths());
    Get.put(ResponsiveUtils());
    client = FakeDriveIntentClient();
    blobAccess = FakeUnauthenticatedBlobAccessApi();
  });

  tearDown(() async {
    await ToastView.dismiss();
    Get.reset();
  });

  Future<AppLocalizations> pumpApp(WidgetTester tester) async {
    late BuildContext context;
    // Get.overlayContext sits above every overlay entry, so a toast needs this outer Overlay.
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Overlay(initialEntries: [
        OverlayEntry(
          builder: (_) => GetMaterialApp(
            localizationsDelegates: const [AppLocalizationsDelegate()],
            home: Builder(builder: (c) {
              context = c;
              return const SizedBox();
            }),
          ),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
    return AppLocalizations.of(context);
  }

  ProviderContainer makeContainer({
    WorkplaceAccessModeRunner? runner,
    bool hasDrive = true,
    EmailRepository? keywords,
  }) {
    final container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        savedToDriveKeywordRepositoryProvider.overrideWithValue(keywords ?? FakeKeywordEmailRepository()),
        workplaceAccessModeRunnerProvider.overrideWithValue(
          runner ?? FakeWorkplaceAccessModeRunner(),
        ),
        blobAccessOverride(blobAccess),
        saveToDriveAvailabilityProvider.overrideWithValue(
          SaveToDriveAvailability(
            account: account,
            platformUrl: hasDrive ? Uri.https('drive.example.com') : null,
            unsupported: const {},
          ),
        ),
      ],
    );
    container.read(activeAccountProvider.notifier).applySession(account.session);
    view = container.listen(sessionProvider, (_, _) {});
    // Held open so its autodispose timer does not outlive the widget test.
    container.listen(driveLookupSessionProvider(scopeKey), (_, _) {});
    openContainer = container;
    return container;
  }

  // Disposed inside the test so the results store's eviction timer does not outlive it.
  void savingTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      openContainer?.dispose();
      openContainer = null;
      await tester.pump(const Duration(seconds: 9)); // a pill toast's own timer
    });
  }

  Future<void> flush(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  Finder pillOf(AppLocalizations l) => find.widgetWithText(OutlinedButton, l.organize);

  Future<void> tapPill(WidgetTester tester, AppLocalizations l) async {
    await tester.tap(pillOf(l));
    await flush(tester);
  }

  // A save with a Drive URL ends with the Organize pill toast (core pill_toast_test), not the plain one.
  savingTest('a saved file ends with the pill toast instead of the plain one', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, isEmpty);
    expect(pillOf(l), findsOneWidget);
    expect(container.read(saveToDriveResultsProvider).values.single.blobs['blob-1']?.showsSaved, isTrue);
  });

  savingTest('a keyword write that throws at once does not count the saved file twice', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer(keywords: _ThrowingKeywordRepository());
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(find.text(l.savedToTwakeDrive), findsOneWidget);
    expect(pillOf(l), findsOneWidget);
  });

  savingTest('a size mismatch ends with the upload failure toast', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, ['error:${l.couldNotSaveTheAttachment}']);
  });

  savingTest('a failed token exchange says Drive could not be reached', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer(runner: _FailingExchangeRunner());

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, ['error:${l.couldNotReachDrive}']);
  });

  savingTest('an unsupported upload hides Save for the session', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.unsupported));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(container.read(saveToDriveSupportProvider), {WorkplaceAction.upload, WorkplaceAction.lookup});
    expect(toast.messages, ['error:${l.saveToDriveNotAvailable}']);
  });

  savingTest('leaving the view during a save shows no toast', (tester) async {
    await pumpApp(tester);
    final container = makeContainer();
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);
    view.close();
    await tester.pump(const Duration(milliseconds: 10));
    upload.complete(const DriveUploadNotSaved(DriveNotSavedReason.stopped));
    await flush(tester);

    expect(toast.messages, isEmpty);
  });

  savingTest('a blob already saved is not uploaded again', (tester) async {
    await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    await flush(tester);
    session.saveOne(first);
    await flush(tester);

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(blobAccess.mintedBlobIds, hasLength(1));
  });

  savingTest('a save that ends saved after the view is left shows no toast', (tester) async {
    await pumpApp(tester);
    final container = makeContainer();
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);
    view.close();
    await tester.pump(const Duration(milliseconds: 10));
    expect(container.exists(sessionProvider), isFalse);
    upload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await flush(tester);

    expect(toast.messages, isEmpty);
  });

  savingTest('leaving the view while the URL is minted starts no upload', (tester) async {
    await pumpApp(tester);
    final gate = Completer<void>();
    blobAccess = _GatedBlobAccessApi(gate.future);
    final container = makeContainer();

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);
    view.close();
    await tester.pump(const Duration(milliseconds: 10));
    expect(container.exists(sessionProvider), isFalse);
    gate.complete();
    await flush(tester);

    expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
    expect(client.requests, isEmpty);
  });

  savingTest('an upload with no answer asks to check Drive', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, ['error:${l.couldNotConfirmTheSave}']);
  });

  savingTest('a blob URL mint that times out says the attachment could not be got', (tester) async {
    final l = await pumpApp(tester);
    blobAccess.error = const BlobAccessTimeout();
    final container = makeContainer();

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(client.requests, isEmpty);
    expect(toast.messages, ['error:${l.couldNotGetTheAttachment}']);
  });

  savingTest('a save that fails while offline says the attachment could not be got', (tester) async {
    final l = await pumpApp(tester);
    final urgent = _UrgentHandler<NoNetworkError>();
    Get.put<UrgentExceptionHandler>(urgent);
    blobAccess.error = const NoNetworkError();
    final container = makeContainer();

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(urgent.handled, hasLength(1));
    expect(client.requests, isEmpty);
    expect(toast.messages, ['error:${l.couldNotGetTheAttachment}']);
  });

  savingTest('a server error on the mint says the attachment could not be got', (tester) async {
    final l = await pumpApp(tester);
    final urgent = _UrgentHandler<BadCredentialsException>();
    Get.put<UrgentExceptionHandler>(urgent);
    blobAccess.error = const InternalServerError();
    final container = makeContainer();

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(urgent.handled, isEmpty);
    expect(client.requests, isEmpty);
    expect(toast.messages, ['error:${l.couldNotGetTheAttachment}']);
  });

  savingTest('a save cut by another urgent error shows no toast of its own', (tester) async {
    await pumpApp(tester);
    final urgent = _UrgentHandler<BadCredentialsException>();
    Get.put<UrgentExceptionHandler>(urgent);
    blobAccess.error = const BadCredentialsException();
    final container = makeContainer();

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(urgent.handled, hasLength(1));
    expect(toast.messages, isEmpty);
  });

  savingTest('an upload that throws says Drive could not be reached', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);
    upload.completeError(StateError('host crashed'));
    await flush(tester);

    expect(toast.messages, ['error:${l.couldNotReachDrive}']);
  });

  savingTest('a refused intent says Drive access was denied', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.forbidden));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, ['error:${l.driveAccessDenied}']);
  });

  savingTest('two saves of one email end with one run toast', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final firstUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    client.outcomes['blob-2'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2'));
    await flush(tester);
    expect(client.uploadedBlobIds, ['blob-1']);
    firstUpload.complete(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));
    await flush(tester);

    expect(toast.messages, isEmpty);
    expect(
      find.text('${l.saveRunSaved(1)}, ${l.saveRunNotSaved(1)}. ${l.couldNotSaveTheAttachment}'),
      findsOneWidget,
    );
    expect(pillOf(l), findsOneWidget);
    expect(container.read(saveToDriveResultsProvider).values.single.blobs['blob-2']?.showsSaved, isTrue);
  });

  savingTest('an email found already saved leaves the unreferenced warning of the earlier pill', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final firstUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    client.outcomes['blob-2'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    final otherEmail = makeSaveTarget(account, 'blob-3', emailId: 'email-2');
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2'));
    session.saveOne(otherEmail);
    await flush(tester);
    // Drive already holds blob-3: the last email's run ends with no toast of its own.
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: account.accountId,
        emailKey: otherEmail.emailKey,
        generation: results.generation,
      ),
      'blob-3',
      BlobSavedResult(const DriveStoredFile(fileId: 'f3'), DateTime.now()),
    );
    firstUpload.complete(const DriveUploadSavedUnreferenced(DriveStoredFile(fileId: 'f1')));
    await flush(tester);

    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
    final warning = '${l.savedToTwakeDrive}. ${l.otherDevicesWillNotShowSaved(1)}';
    expect(toast.messages, isEmpty);
    expect(find.text(warning), findsOneWidget);
    expect(pillOf(l), findsOneWidget);
  });

  savingTest('each email of a run organizes only its own files', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final secondUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f1')));
    client.outcomes['blob-2'] = secondUpload.future;
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2', emailId: 'email-2'));
    await flush(tester);
    await tapPill(tester, l);
    expect(client.moveConfigs.last.fileIds, ['f1']);

    secondUpload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    await flush(tester);
    await tapPill(tester, l);
    expect(client.moveConfigs.last.fileIds, ['f2']);
  });

  savingTest('a run with a failure still warns that other devices will not show the unreferenced file', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSavedUnreferenced(DriveStoredFile(fileId: 'f1')));
    client.outcomes['blob-2'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2'));
    await flush(tester);

    expect(find.textContaining(l.saveRunNotSaved(1)), findsOneWidget);
    // ADR-0118 Errors: a run with any unreferenced file says other devices will not show it.
    expect(
      find.textContaining(RegExp('other devices will not show it', caseSensitive: false)),
      findsOneWidget,
    );
  });

  savingTest('a failed email offers no Organize for the files of another', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final secondUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f1')));
    client.outcomes['blob-2'] = secondUpload.future;
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2', emailId: 'email-2'));
    await flush(tester);
    expect(pillOf(l), findsOneWidget);
    await ToastView.dismiss();
    await tester.pump();

    secondUpload.complete(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));
    await flush(tester);

    expect(toast.messages, ['error:${l.couldNotSaveTheAttachment}']);
    expect(pillOf(l), findsNothing);
  });

  savingTest('a toast that throws does not block the next email', (tester) async {
    await pumpApp(tester);
    final container = makeContainer();
    await Get.delete<AppToast>();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));
    client.outcomes['blob-2'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2', emailId: 'email-2'));
    await flush(tester);

    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
    expect(container.read(sessionProvider), isEmpty);
  });

  savingTest('a run that ends on a LOOKUP hit still offers Organize', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final firstUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(makeSaveTarget(account, 'blob-2'));
    await flush(tester);
    // Drive already holds blob-2: the queued file is skipped, not uploaded.
    final results = container.read(saveToDriveResultsProvider.notifier);
    results.writeSaveOutcome(
      EmailResultsScope(
        accountId: account.accountId,
        emailKey: first.emailKey,
        generation: results.generation,
      ),
      'blob-2',
      BlobSavedResult(const DriveStoredFile(fileId: 'f2'), DateTime.now()),
    );
    firstUpload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f1')));
    await flush(tester);

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(pillOf(l), findsOneWidget);
    await tapPill(tester, l);
    expect(client.moveConfigs.single.fileIds, ['f1']);
  });

  savingTest('a second run starts with an empty saved list', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f1')));
    client.outcomes['blob-2'] = Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f2')));
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    await flush(tester);
    session.saveOne(makeSaveTarget(account, 'blob-2'));
    await flush(tester);
    await tapPill(tester, l);

    expect(client.moveConfigs.single.fileIds, ['f2']);
  });

  savingTest('no pill when Drive has no platform URL', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer(hasDrive: false);

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);

    expect(toast.messages, ['error:${l.saveToDriveNotAvailable}']);
    expect(pillOf(l), findsNothing);
  });

  savingTest('a run over two files organizes both from the first folder', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    final firstUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    client.outcomes['blob-2'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f2', dirId: 'dir-b')));
    final otherEmail = makeSaveTarget(account, 'blob-2');
    final session = container.read(sessionProvider.notifier);

    session.saveOne(first);
    session.saveOne(otherEmail);
    await flush(tester);
    firstUpload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f1', dirId: 'dir-a')));
    await flush(tester);
    client.moveAnswer = Future.value(const DriveMoveDone([
      DriveStoredFile(fileId: 'f1', dirId: 'new-dir'),
      DriveStoredFile(fileId: 'f2', dirId: 'new-dir'),
    ]));
    await tapPill(tester, l);

    final config = client.moveConfigs.single;
    expect(config.fileIds, ['f1', 'f2']);
    expect(config.defaultDirId, 'dir-a');
    final results = container.read(saveToDriveResultsProvider.notifier);
    expect(results.resultOf(first.emailKey, 'blob-1'), isA<BlobSavedResult>().having((r) => r.file.dirId, 'dirId', 'new-dir'));
    expect(results.resultOf(otherEmail.emailKey, 'blob-2'), isA<BlobSavedResult>().having((r) => r.file.dirId, 'dirId', 'new-dir'));
  });

  savingTest('the pill still organizes and records the move after the view is left', (tester) async {
    final l = await pumpApp(tester);
    final container = makeContainer();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f1', dirId: 'saved-dir')));

    container.read(sessionProvider.notifier).saveOne(first);
    await flush(tester);
    view.close();
    await tester.pump(const Duration(milliseconds: 10));
    expect(container.exists(sessionProvider), isFalse);
    client.moveAnswer = Future.value(const DriveMoveDone([
      DriveStoredFile(fileId: 'f1', dirId: 'new-dir', path: '/Docs/a.pdf'),
    ]));
    await tapPill(tester, l);

    expect(client.moveConfigs.single.fileIds, ['f1']);
    expect(
      container.read(saveToDriveResultsProvider.notifier).resultOf(first.emailKey, 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file.dirId, 'dirId', 'new-dir'),
    );
    expect(toast.messages, ['success:${l.movedTo('/Docs')}']);
  });
}
