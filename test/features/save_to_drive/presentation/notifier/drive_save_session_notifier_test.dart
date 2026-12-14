import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:dio/dio.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';
import 'package:get/get.dart' hide Response;
import 'package:tmail_ui_user/features/base/urgent_exception_handler.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource_impl/blob_access_datasource_impl.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/exception_thrower.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/state/mint_blob_url_state.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/blob_access_providers.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';

import '../../../../fixtures/capturing_log_handler.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final sessionProvider = driveSaveSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );
  const file = DriveStoredFile(fileId: 'file-1');
  const saved = DriveUploadSaved(file);

  final first = makeSaveTarget(account, 'blob-1');
  final second = makeSaveTarget(account, 'blob-2');

  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late FakeUnauthenticatedBlobAccessApi blobAccess;
  late FakeKeywordEmailRepository keywordRepository;
  late DriveSaveSession session;
  late ProviderSubscription<Map<String, BlobActivity>> subscription;

  setUp(() {
    client = FakeDriveIntentClient();
    blobAccess = FakeUnauthenticatedBlobAccessApi();
    keywordRepository = FakeKeywordEmailRepository();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(
          FakeWorkplaceAccessModeRunner(),
        ),
        blobAccessOverride(blobAccess),
        savedToDriveKeywordRepositoryProvider.overrideWithValue(keywordRepository),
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
    subscription = container.listen(sessionProvider, (_, _) {});
    session = container.read(sessionProvider.notifier);
  });

  Map<String, BlobActivity> activity() => container.read(sessionProvider);

  BlobDriveResult? resultOf(SaveToDriveTarget target) =>
      container.read(saveToDriveResultsProvider.notifier).resultOf(
            target.emailKey,
            target.attachment.blobId!.value,
          );

  // The fakes use only microtasks and the completers controlled by each test.
  Future<void> flushSaveQueue() => Future<void>.delayed(Duration.zero);

  Future<void> finishFirstSaveAfter(FutureOr<void> Function() interruption) async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;
    session.saveOne(first);
    await flushSaveQueue();
    await interruption();
    upload.complete(saved);
    await flushSaveQueue();
  }

  test('stores a saved upload and clears its activity', () async {
    client.outcomes['blob-1'] = Future.value(saved);

    session.saveOne(first);
    expect(activity(), {first.blobKey: BlobActivity.queued});
    await flushSaveQueue();

    expect(resultOf(first), isA<BlobSavedResult>().having((r) => r.file, 'file', file));
    expect(activity(), isEmpty);
    expect(client.uploadedBlobIds, ['blob-1']);
    expect(client.requests.single.url, blobAccess.blobUrl);
  });

  test('stores a saved unreferenced upload', () async {
    client.outcomes['blob-1'] = Future.value(const DriveUploadSavedUnreferenced(file));

    session.saveOne(first);
    await flushSaveQueue();

    expect(
      resultOf(first),
      isA<BlobSavedUnreferencedResult>().having((r) => r.file, 'file', file),
    );
    expect(activity(), isEmpty);
  });

  test('clears activity without storing a result after a quota refusal', () async {
    client.outcomes['blob-1'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.quotaExceeded));

    session.saveOne(first);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(resultOf(first), isNull);
    expect(activity(), isEmpty);
  });

  test('keeps a size mismatch as a result that does not show saved, so the file can be saved again', () async {
    client.outcomes['blob-1'] = Future.value(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));

    session.saveOne(first);
    await flushSaveQueue();

    expect(resultOf(first), isA<BlobSizeMismatchResult>());
    expect(resultOf(first)!.showsSaved, isFalse);

    client.outcomes['blob-1'] = Future.value(saved);
    session.saveOne(first);
    await flushSaveQueue();
    expect(client.uploadedBlobIds, ['blob-1', 'blob-1']);
    expect(resultOf(first), isA<BlobSavedResult>());
  });

  test('keeps an unconfirmed upload with its dispatch time', () async {
    final sentAt = DateTime.utc(2026, 12, 4, 10);
    client.outcomes['blob-1'] = Future.value(
      DriveUploadUnconfirmed(DriveUnconfirmedReason.timeout, dispatchedAt: sentAt),
    );

    session.saveOne(first);
    await flushSaveQueue();

    expect(
      resultOf(first),
      isA<BlobNotConfirmedResult>().having((r) => r.dispatchedAt, 'dispatchedAt', sentAt),
    );
    expect(activity(), isEmpty);
  });

  for (final timedOut in [false, true]) {
    final failure = timedOut ? 'times out' : 'is refused';
    test('skips upload and clears activity when the blob mint $failure', () async {
      if (timedOut) {
        blobAccess.error = const BlobAccessTimeout();
      } else {
        blobAccess.result = const BlobAccessRefused(BlobAccessDenied());
      }

      session.saveOne(first);
      await flushSaveQueue();

      expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
      expect(client.requests, isEmpty);
      expect(resultOf(first), isNull);
      expect(activity(), isEmpty);
    });
  }

  test('marks the upload unsupported when the server has no blob access', () async {
    blobAccess.error = const BlobAccessNotSupported();

    session.saveOne(first);
    await flushSaveQueue();

    expect(container.read(saveToDriveSupportProvider), {WorkplaceAction.upload});
    expect(client.requests, isEmpty);
    expect(activity(), isEmpty);
  });

  test('ignores a second save for a blob already being uploaded', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    expect(activity(), {first.blobKey: BlobActivity.saving});

    session.saveOne(first);
    expect(activity(), {first.blobKey: BlobActivity.saving});
    upload.complete(saved);
    await flushSaveQueue();

    expect(blobAccess.mintedBlobIds, [Id('blob-1')]);
    expect(client.uploadedBlobIds, ['blob-1']);
    expect(activity(), isEmpty);
  });

  test('uploads two blobs in the order they were queued', () async {
    final firstUpload = Completer<DriveUploadOutcome>();
    final secondUpload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = firstUpload.future;
    client.outcomes['blob-2'] = secondUpload.future;

    session.saveOne(first);
    session.saveOne(second);
    await flushSaveQueue();

    expect(activity(), {
      first.blobKey: BlobActivity.saving,
      second.blobKey: BlobActivity.queued,
    });
    expect(client.uploadedBlobIds, ['blob-1']);

    firstUpload.complete(saved);
    await flushSaveQueue();

    expect(client.uploadedBlobIds, ['blob-1', 'blob-2']);
    expect(activity(), {second.blobKey: BlobActivity.saving});
    expect(resultOf(first), isA<BlobSavedResult>());

    secondUpload.complete(saved);
    await flushSaveQueue();

    expect(activity(), isEmpty);
    expect(resultOf(second), isA<BlobSavedResult>());
  });

  test('disposing during an upload cancels its signal', () async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;

    session.saveOne(first);
    await flushSaveQueue();
    expect(currentContext, isNull);
    expect(client.uploadedBlobIds, ['blob-1']);
    final signal = client.cancelSignal!;
    expect(signal.isCancelled, isFalse);

    container.dispose();
    expect(signal.isCancelled, isTrue);

    upload.complete(saved);
    await flushSaveQueue();
  });

  test('keeps a save that finishes after the view is left', () async {
    await finishFirstSaveAfter(() {
      subscription.close();
      return container.pump();
    });

    expect(resultOf(first), isA<BlobSavedResult>());
  });

  test('runs the next save after one fails', () async {
    client.outcomes['blob-1'] = Future.delayed(Duration.zero, () => throw StateError('boom'));
    client.outcomes['blob-2'] = Future.value(saved);

    session.saveOne(first);
    session.saveOne(second);
    await flushSaveQueue();
    await flushSaveQueue();

    expect(activity(), isEmpty);
    expect(resultOf(first), isNull);
    expect(resultOf(second), isA<BlobSavedResult>());
  });

  test('drops a save that finishes after the shown account was cleared', () async {
    await finishFirstSaveAfter(() => container.read(activeAccountProvider.notifier).clear());

    expect(resultOf(first), isNull);
  });

  test('drops a save that ends after a logout, even when the same account signs in again', () async {
    await finishFirstSaveAfter(() {
      final activeAccount = container.read(activeAccountProvider.notifier);
      activeAccount.clear();
      activeAccount.applySession(account.session);
    });

    expect(client.uploadedBlobIds, ['blob-1']);
    expect(resultOf(first), isNull);
  });

  group('blob URL mint failure', () {
    DioException httpFailure(int status) => DioException(
          requestOptions: RequestOptions(),
          response: Response(requestOptions: RequestOptions(), statusCode: status),
        );

    // The notifier as it would run with the app's blob access data source.
    DriveSaveSession sessionWithSharedHandling(ExceptionThrower thrower) {
      final shared = ProviderContainer.test(
        overrides: [
          driveIntentClientProvider.overrideWithValue(client),
          workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
          savedToDriveKeywordRepositoryProvider.overrideWithValue(keywordRepository),
          unauthenticatedBlobAccessApiProvider.overrideWithValue(blobAccess),
          blobAccessDataSourceProvider.overrideWithValue(BlobAccessDataSourceImpl(blobAccess, thrower)),
          saveToDriveAvailabilityProvider.overrideWithValue(
            SaveToDriveAvailability(
              account: account,
              platformUrl: Uri.https('drive.example.com'),
              unsupported: const {},
            ),
          ),
        ],
      );
      shared.read(activeAccountProvider.notifier).applySession(account.session);
      shared.listen(sessionProvider, (_, _) {});
      return shared.read(sessionProvider.notifier);
    }

    tearDown(Get.reset);

    test('an HTTP failure reaches the shared exception handling', () async {
      final thrower = _RecordingExceptionThrower();
      blobAccess.error = httpFailure(500);

      sessionWithSharedHandling(thrower).saveOne(first);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(thrower.errors, [blobAccess.error]);
      expect(client.uploadedBlobIds, isEmpty);
    });

    test('a 401 is routed as an urgent exception, like other Riverpod calls', () async {
      final urgent = _RecordingUrgentExceptionHandler();
      Get.put<UrgentExceptionHandler>(urgent);
      blobAccess.error = httpFailure(401);

      sessionWithSharedHandling(RemoteExceptionThrower()).saveOne(first);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(urgent.handled, [
        isA<MintBlobUrlFailure>().having((f) => f.exception, 'exception', isA<BadCredentialsException>()),
      ]);
      expect(client.uploadedBlobIds, isEmpty);
    });
  });

  group('savedtodrive keyword', () {
    test('is set once after a save', () async {
      client.outcomes['blob-1'] = Future.value(saved);
      client.outcomes['blob-2'] = Future.value(saved);

      session.saveOne(first);
      session.saveOne(second);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, [first.emailId]);
    });

    test('is not set when the email already has it', () async {
      client.outcomes['blob-1'] = Future.value(saved);

      session.saveOne(makeSaveTarget(account, 'blob-1', keywords: {savedToDriveKeyword: true}));
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, isEmpty);
    });

    test('is not set after a failed save', () async {
      client.outcomes['blob-1'] = Future.value(
        const DriveUploadNotSaved(DriveNotSavedReason.uploadError),
      );

      session.saveOne(first);
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, isEmpty);
    });

    test('a failed write keeps the save result', () async {
      client.outcomes['blob-1'] = Future.value(saved);
      keywordRepository.error = StateError('rejected');

      session.saveOne(first);
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, [first.emailId, first.emailId]);
      expect(resultOf(first), isA<BlobSavedResult>());
    });

    test('a failed write is retried on the next save of the same email', () async {
      client.outcomes['blob-1'] = Future.value(saved);
      client.outcomes['blob-2'] = Future.value(saved);
      keywordRepository.error = StateError('rejected');

      session.saveOne(first);
      await flushSaveQueue();
      keywordRepository.error = null;
      session.saveOne(second);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, List.filled(3, first.emailId));
    });

    test('a write that fails once is retried right away', () async {
      client.outcomes['blob-1'] = Future.value(saved);
      keywordRepository.nextError = StateError('transient');

      session.saveOne(first);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, [first.emailId, first.emailId]);
    });

    test('a failed write is logged', () async {
      final logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      client.outcomes['blob-1'] = Future.value(saved);
      keywordRepository.error = StateError('rejected');

      session.saveOne(first);
      await flushSaveQueue();

      expect(logHandler.errorRecords.single.exception, keywordRepository.error);
    });

    test('a 401 on the write is routed as an urgent exception, like the blob URL mint', () async {
      final urgent = _RecordingUrgentExceptionHandler();
      Get.put<UrgentExceptionHandler>(urgent);
      addTearDown(Get.reset);
      client.outcomes['blob-1'] = Future.value(saved);
      keywordRepository.error = const BadCredentialsException();

      session.saveOne(first);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(urgent.handled, [isA<BadCredentialsException>()]);
      expect(keywordRepository.markedEmailIds, [first.emailId]);
    });

    test('a refused write is tried once, logs no error and is not retried on the next save', () async {
      final logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      client.outcomes['blob-1'] = Future.value(saved);
      client.outcomes['blob-2'] = Future.value(saved);
      keywordRepository.error = ForbiddenMethodResponse();

      session.saveOne(first);
      await flushSaveQueue();
      session.saveOne(second);
      await flushSaveQueue();
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, [first.emailId]);
      expect(logHandler.errorRecords, isEmpty);
    });

    test('a server failure is retried once', () async {
      client.outcomes['blob-1'] = Future.value(saved);
      keywordRepository.error = MethodLevelErrors(ErrorMethodResponse.serverFail);

      session.saveOne(first);
      await flushSaveQueue();

      expect(keywordRepository.markedEmailIds, [first.emailId, first.emailId]);
    });
  });

  test('without an email repository a save does not start', () async {
    final unbound = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        blobAccessOverride(blobAccess),
        saveToDriveAvailabilityProvider.overrideWithValue(
          SaveToDriveAvailability(
            account: account,
            platformUrl: Uri.https('drive.example.com'),
            unsupported: const {},
          ),
        ),
      ],
    );
    unbound.read(activeAccountProvider.notifier).applySession(account.session);
    unbound.listen(sessionProvider, (_, _) {});
    client.outcomes['blob-1'] = Future.value(saved);

    expect(() => unbound.read(sessionProvider.notifier).saveOne(first), returnsNormally);
    await flushSaveQueue();

    expect(unbound.read(sessionProvider), isEmpty);
    expect(client.uploadedBlobIds, isEmpty);
  });
}

class _RecordingExceptionThrower implements ExceptionThrower {
  final errors = <Object?>[];

  @override
  Never throwException(dynamic error, dynamic stackTrace) {
    errors.add(error);
    throw error as Object;
  }
}

class _RecordingUrgentExceptionHandler implements UrgentExceptionHandler {
  final handled = <Object?>[];

  @override
  bool validateUrgentException(dynamic exception) => exception is BadCredentialsException;

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) =>
      handled.add(failure ?? exception);
}
