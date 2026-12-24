import 'dart:async';

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/drive_intent_cancel_signal.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

class _ErrorLevelRecorder extends LogHandler {
  final records = <LogRecord>[];

  @override
  bool acceptsLevel(Level level) => level == Level.error || level == Level.critical;

  @override
  void handle(LogRecord record) => records.add(record);
}

class _OfflineRunner extends Fake implements WorkplaceAccessModeRunner {
  @override
  Future<T> runSession<T>(
    Uri platformUrl,
    BridgePolicy bridgePolicy,
    WorkplaceSessionBody<T> body,
  ) async =>
      throw WorkplaceTokenUnavailableException('Drive access token exchange failed');
}

class _OfflineUploadClient extends FakeDriveIntentClient {
  @override
  Future<DriveUploadOutcome> upload(
    WorkplaceAccessSession session,
    Uri platformUrl,
    DriveUploadRequest request, {
    DriveIntentCancelSignal? cancel,
  }) async =>
      throw WorkplaceTokenUnavailableException('Drive access token exchange failed');
}

/// A bug inside the upload, as `[].first` on an empty list.
class _BrokenRunner extends Fake implements WorkplaceAccessModeRunner {
  @override
  Future<T> runSession<T>(
    Uri platformUrl,
    BridgePolicy bridgePolicy,
    WorkplaceSessionBody<T> body,
  ) async =>
      throw StateError('No element');
}

/// Expected failures the user sees as a toast are not error events:
/// error and critical levels reach Sentry when error reports are on.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final account = ActiveAccount.personal(DelegationFixtures.session());
  final sessionProvider = driveSaveSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );

  late _ErrorLevelRecorder recorder;
  late FakeUnauthenticatedBlobAccessApi blobAccess;

  setUp(() {
    recorder = _ErrorLevelRecorder();
    AppLoggerRegistry.instance.registerHandler(recorder);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    blobAccess = FakeUnauthenticatedBlobAccessApi();
  });

  Future<ProviderSubscription<Object?>> saveOnce({
    WorkplaceAccessModeRunner? runner,
    FakeDriveIntentClient? client,
  }) async {
    final container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client ?? FakeDriveIntentClient()),
        workplaceAccessModeRunnerProvider.overrideWithValue(
          runner ?? FakeWorkplaceAccessModeRunner(),
        ),
        savedToDriveKeywordRepositoryProvider.overrideWithValue(FakeKeywordEmailRepository()),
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
    container.read(activeAccountProvider.notifier).applySession(account.session);
    final subscription = container.listen(sessionProvider, (_, _) {});
    container.read(sessionProvider.notifier).saveOne(makeSaveTarget(account, 'blob-1'));
    await pumpEventQueue();
    return subscription;
  }

  test('a failed token exchange, as when offline, logs no error event', () async {
    await saveOnce(runner: _OfflineRunner());

    expect(recorder.records, isEmpty);
  });

  test('an upload whose token renewal fails logs no error event', () async {
    await saveOnce(client: _OfflineUploadClient());

    expect(recorder.records, isEmpty);
  });

  test('a refused blob URL logs no error event', () async {
    blobAccess.error = const BlobAccessDenied(type: 'forbidden');

    await saveOnce();

    expect(recorder.records, isEmpty);
  });

  test('leaving the view during an upload logs no error event', () async {
    final upload = Completer<DriveUploadOutcome>();
    final client = FakeDriveIntentClient()..outcomes['blob-1'] = upload.future;
    final subscription = await saveOnce(client: client);

    subscription.close();
    await pumpEventQueue();
    upload.complete(const DriveUploadNotSaved(DriveNotSavedReason.uploadError));
    await pumpEventQueue();

    expect(recorder.records, isEmpty);
  });

  test('leaving the view while iOS grants background time logs no error event', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const channel = MethodChannel('twake.mail/background_task');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final granted = Completer<int>();
    messenger.setMockMethodCallHandler(
      channel, (call) async => call.method == 'begin' ? granted.future : null);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    final subscription = await saveOnce();

    subscription.close();
    await pumpEventQueue();
    granted.complete(1);
    await pumpEventQueue();

    expect(recorder.records, isEmpty);
  });

  test('a bug that throws a StateError still logs an error event', () async {
    await saveOnce(runner: _BrokenRunner());

    expect(recorder.records, hasLength(1));
  });
}
