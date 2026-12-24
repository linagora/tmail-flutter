import 'dart:async';
import 'dart:typed_data';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:dio/dio.dart' hide Response;
import 'package:dio/dio.dart' as dio show Response;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:model/upload/file_info.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/drive_oversize_attachment_recovery.dart';
import 'package:tmail_ui_user/features/upload/data/network/upload_request_extra.dart';
import 'package:tmail_ui_user/main/exceptions/remote/authentication_exception.dart';
import 'package:tmail_ui_user/features/upload/domain/validator/attachment_upload_failure.dart';
import 'package:tmail_ui_user/features/upload/domain/validator/attachment_upload_limits.dart';
import 'package:tmail_ui_user/features/upload/domain/validator/attachment_upload_request.dart';
import 'package:tmail_ui_user/features/upload/domain/validator/attachment_upload_size_snapshot.dart';
import 'package:tmail_ui_user/features/upload/presentation/dialog/drive_oversize_upload_dialog_view.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/drive_oversize_transfer_state.dart';
import 'package:tmail_ui_user/features/upload/presentation/providers/drive_oversize_transfer_notifier.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_attachment_uri_value_notifier_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_oversize_uploader_provider.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';

import '../../../../fixtures/capturing_log_handler.dart';
import '../../../../fixtures/widget_fixtures.dart';
import 'package:workplace/domain/entity/drive_uploaded_file.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';
import 'package:workplace/domain/entity/workplace_upload_file_spec.dart';
import 'package:workplace/domain/entity/workplace_upload_transfer.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';
import 'package:workplace/domain/usecase/upload_drive_file_interactor.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/presentation/model/drive_pick_state.dart';

final _platformUrl = Uri.parse('https://platform.example.com');
const _failure = MaxEmailAttachmentSizeExceeded(1000);

// One outcome per fileName: a Uri (success), a String (upload fails), or a
// _Failure mirroring a real transport outcome.
enum _Failure { cancelled, uploadConflict, shareLinkForbidden }

DioException _httpError(int statusCode) => DioException(
      requestOptions: RequestOptions(path: ''),
      response: dio.Response(requestOptions: RequestOptions(path: ''), statusCode: statusCode),
      type: DioExceptionType.badResponse,
    );

/// The in-flight dialog reads only the attachment size limit from it.
class _FakeDashboardController extends Fake implements MailboxDashBoardController {
  final urgentExceptions = <Exception?>[];

  @override
  bool validateUrgentException(dynamic exception) => exception is RefreshTokenFailedException;

  @override
  void handleUrgentException({Failure? failure, Exception? exception}) => urgentExceptions.add(exception);

  @override
  InternalFinalCallback<void> get onStart => InternalFinalCallback<void>(callback: () {});

  @override
  InternalFinalCallback<void> get onDelete => InternalFinalCallback<void>(callback: () {});

  @override
  UnsignedInt? get maxSizeAttachmentsPerEmail => null;
}

/// Records the message of every failure toast the recovery shows.
class _FakeToastManager extends Fake implements ToastManager {
  final failureMessages = <String?>[];

  @override
  void showMessageFailure(FeatureFailure failure) =>
      failureMessages.add((failure as DrivePickFailure).message);
}

/// Records the message of every warning toast the recovery shows.
/// Any other toast kind throws, so a toast of the wrong kind fails the test.
class _FakeAppToast extends Fake implements AppToast {
  final warningMessages = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #showToastWarningMessage) return super.noSuchMethod(invocation);
    warningMessages.add(invocation.positionalArguments[1] as String);
  }
}

/// The last statuses the dialog showed before the batch was cleared.
Map<String, DriveOversizeTransferStatus> Function() _recordLastStatuses(ProviderContainer container) {
  var last = <String, DriveOversizeTransferStatus>{};
  container.listen<List<DriveOversizeTransferState>>(driveOversizeTransferProvider, (_, rows) {
    if (rows.isNotEmpty) last = {for (final row in rows) row.fileName: row.status};
  });
  return () => last;
}

class _FakeWorkplaceRepository implements WorkplaceRepository {
  final Map<String, dynamic> outcomesByFileName;

  /// Name Drive stores per sent fileName, as after a 409 suffix; defaults to the sent name.
  final storedNames = <String, String>{};

  /// Every spec seen by [uploadFile], so a test can assert what reaches the wire.
  final capturedSpecs = <WorkplaceUploadFileSpec>[];

  /// Every transfer seen by [uploadFile], so a test can assert the cancel wiring.
  final capturedTransfers = <WorkplaceUploadTransfer>[];

  /// While set, an upload stays in flight until it completes.
  Completer<void>? holdUpload;

  /// While set, the token check stays in flight until it completes.
  Completer<void>? holdCheck;

  /// While set, the token check fails with it.
  Object? checkError;

  /// Token checks started.
  int checkCallCount = 0;

  @override
  Future<bool> hasFlatSubdomains(WorkplaceRequestContext context) async {
    checkCallCount++;
    await holdCheck?.future;
    if (checkError != null) throw checkError!;
    return false;
  }

  /// While set, the token exchange stays in flight until it completes.
  Completer<void>? holdExchange;

  /// While set, minting the share link stays in flight until it completes.
  Completer<void>? holdShareLink;

  /// When true the token exchange fails with a non-retryable server error.
  bool failExchange = false;

  /// When true the token exchange fails with a stale-token 401.
  bool staleExchange = false;

  _FakeWorkplaceRepository(this.outcomesByFileName);

  @override
  Future<String> exchangeToken(Uri platformUrl, String oidcIdToken) async {
    await holdExchange?.future;
    if (failExchange) throw _httpError(500);
    if (staleExchange) throw _httpError(401);
    return 'drive-token';
  }

  @override
  Future<WorkplaceIntent> createIntent({
    required Uri platformUrl,
    required WorkplaceAccessMode accessMode,
    required WorkplaceIntentConfig config,
  }) => throw UnimplementedError();

  @override
  Future<DriveUploadedFile> uploadFile({
    required WorkplaceRequestContext context,
    required WorkplaceUploadFileSpec spec,
    WorkplaceUploadTransfer transfer = const WorkplaceUploadTransfer(),
  }) async {
    capturedSpecs.add(spec);
    capturedTransfers.add(transfer);
    await holdUpload?.future;
    return _uploadOutcome(spec);
  }

  /// An exception outcome is thrown as it is, such as a dead session's.
  void _throwIfException(Object? outcome) {
    if (outcome is Exception) throw outcome;
  }

  /// One outcome per fileName: succeeds unless it maps to a specific failure.
  Future<DriveUploadedFile> _uploadOutcome(WorkplaceUploadFileSpec spec) async {
    _throwIfException(outcomesByFileName[spec.fileName]);
    switch (outcomesByFileName[spec.fileName]) {
      case _Failure.cancelled:
        throw WorkplaceUploadCancelledException();
      case _Failure.uploadConflict:
        throw _httpError(409);
      case 'not-a-uri':
        throw DioException(requestOptions: RequestOptions(path: ''), message: 'upload failed');
      default:
        return DriveUploadedFile(
          fileId: 'file-${spec.fileName}',
          name: storedNames[spec.fileName] ?? spec.fileName,
        );
    }
  }

  @override
  Future<Uri> createShareLink({
    required WorkplaceRequestContext context,
    required String fileId,
  }) async {
    await holdShareLink?.future;
    final outcome = outcomesByFileName[fileId.replaceFirst('file-', '')];
    if (outcome is Uri) return outcome;
    throw _httpError(403);
  }
}

FileInfo _makeFile(String name, {bool isInline = false, String? sourceUrl}) => sourceUrl != null
    ? FileBlobInfo(
        fileName: name,
        fileSize: 100,
        isInline: isInline,
        sourceUrl: sourceUrl,
        openRead: ([start, end]) => const Stream<List<int>>.empty(),
      )
    : FileBytesInfo(
        fileName: name,
        fileSize: 100,
        isInline: isInline,
        bytes: Uint8List.fromList(List.filled(100, 1)),
      );

AttachmentUploadRequest _makeRequest(List<FileInfo> files) => AttachmentUploadRequest(
      sizes: const AttachmentUploadSizeSnapshot(
        currentAllAttachmentBytes: 0,
        proposedAllAttachmentBytes: 0,
        currentRegularAttachmentBytes: 0,
        proposedRegularAttachmentBytes: 0,
      ),
      limits: const AttachmentUploadLimits(warningLimitBytes: 1000),
      files: files,
    );

/// The indeterminate bar animates forever, so pumpAndSettle can't be used while
/// a dialog is up: a frame to start the route transition, one past its end, one to finalize.
Future<void> _settleDialogRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

typedef _Setup = ({
  DriveOversizeAttachmentRecovery recovery,
  ProviderContainer container,
  _FakeWorkplaceRepository repository,
  _FakeToastManager toast,
  AppLocalizations appLocalizations,
});

/// [platformUri] defaults to a non-null platform URL; pass `null` explicitly
/// to test the "Drive unavailable" decline path.
Future<_Setup> _setUpRecovery(
  WidgetTester tester, {
  bool driveAvailable = true,
  Map<String, dynamic> outcomesByFileName = const {},
  String? oidcToken = 'oidc-token',
  Future<bool> Function(String html)? insertHtml,
  Future<String?> Function()? oidcRefreshTrigger,
}) async {
  late BuildContext capturedContext;
  final repository = _FakeWorkplaceRepository(outcomesByFileName);
  final toast = _FakeToastManager();
  Get.put<ToastManager>(toast);
  final container = ProviderContainer(overrides: [
    driveAttachmentUriValueProvider.overrideWithValue(
      ValueNotifier<Uri?>(driveAvailable ? _platformUrl : null),
    ),
    driveOversizeUploaderProvider.overrideWithValue((
      runner: WorkplaceAccessModeRunner(
        exchangeTokenInteractor: ExchangeDriveTokenInteractor(repository),
        oidcTokenGetter: () => oidcToken,
        oidcRefreshTrigger: oidcRefreshTrigger ?? () async => null,
      ),
      interactor: UploadDriveFileInteractor(repository),
    )),
  ]);
  await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
    providerContainer: container,
    child: Builder(builder: (context) {
      capturedContext = context;
      return const SizedBox.shrink();
    }),
  ));
  await tester.pumpAndSettle();
  return (
    recovery: DriveOversizeAttachmentRecovery(
      context: capturedContext,
      insertHtml: insertHtml ?? (_) async => true,
    ),
    container: container,
    repository: repository,
    toast: toast,
    appLocalizations: AppLocalizations.of(capturedContext),
  );
}

void main() {
  late CapturingLogHandler logHandler;

  setUp(() {
    Get.testMode = true;
    logHandler = CapturingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logHandler);
  });

  tearDown(() {
    Get.reset();
    AppLoggerRegistry.instance.resetForTesting();
  });

  group('DriveOversizeAttachmentRecovery::recover::', () {
    testWidgets('null Drive uri returns false, no dialog', (tester) async {
      final setup = await _setUpRecovery(tester, driveAvailable: false);

      final result = await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));

      expect(result, isFalse);
      expect(Get.isDialogOpen, isNot(true));
      expect(setup.repository.capturedSpecs, isEmpty);
      setup.container.dispose();
    });

    testWidgets('a request without files returns false and starts no batch', (tester) async {
      final setup = await _setUpRecovery(tester);
      final lastStatuses = _recordLastStatuses(setup.container);

      final result = await setup.recovery.recover(_failure, _makeRequest(const []));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(Get.isDialogOpen, isNot(true));
      expect(lastStatuses(), isEmpty);
      expect(setup.repository.capturedSpecs, isEmpty);
      setup.container.dispose();
    });

    testWidgets('inline-only files are uploaded like any other file', (tester) async {
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'shot.png': link},
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );

      final result = await setup.recovery.recover(
        _failure,
        _makeRequest([_makeFile('shot.png', isInline: true)]),
      );
      expect(result, isTrue);
      await tester.pumpAndSettle();

      expect(setup.repository.capturedSpecs.map((spec) => spec.fileName), ['shot.png']);
      expect(inserted, hasLength(1));
      expect(inserted.single, contains('sharecode=x'));
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      setup.container.dispose();
    });

    testWidgets('card shows the name Drive stored when a conflict suffixed it', (tester) async {
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );
      setup.repository.storedNames['a.zip'] = 'a (1).zip';

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pumpAndSettle();

      expect(inserted.single, contains('a (1).zip'));
      setup.container.dispose();
    });

    testWidgets('success links every file, inserts its card and shows no toast', (tester) async {
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': link},
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );
      final lastStatuses = _recordLastStatuses(setup.container);

      final result = await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      expect(result, isTrue);

      // The transfer is unawaited; pump the event loop until it settles.
      await tester.pumpAndSettle();

      expect(lastStatuses(), {'a.zip': DriveOversizeTransferStatus.linked});
      expect(inserted, hasLength(1));
      expect(inserted.single, contains('sharecode=x'));
      expect(inserted.single, contains('a.zip'));
      expect(setup.toast.failureMessages, isEmpty);
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      expect(Get.isDialogOpen, isNot(true));
      setup.container.dispose();
    });

    testWidgets('one file throws: that row fails, the other still links, one failure toast', (tester) async {
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final setup = await _setUpRecovery(tester, outcomesByFileName: {
        'ok.zip': link,
        'bad.zip': 'not-a-uri',
      });
      final lastStatuses = _recordLastStatuses(setup.container);

      final result = await setup.recovery.recover(
        _failure,
        _makeRequest([_makeFile('ok.zip'), _makeFile('bad.zip')]),
      );
      expect(result, isTrue);
      await tester.pumpAndSettle();

      expect(lastStatuses(), {
        'ok.zip': DriveOversizeTransferStatus.linked,
        'bad.zip': DriveOversizeTransferStatus.failed,
      });
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      setup.container.dispose();
    });

    testWidgets('a takeover shows the in-flight dialog until the batch settles', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
      );
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();

      expect(find.byType(DriveOversizeUploadDialogView), findsOneWidget);
      hold.complete();
      await tester.pumpAndSettle();
      expect(find.byType(DriveOversizeUploadDialogView), findsNothing);
      setup.container.dispose();
    });

    testWidgets('a dialog removed mid-batch cancels the batch it was showing', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
      );
      final hold = Completer<void>();
      addTearDown(() => hold.isCompleted ? null : hold.complete());
      setup.repository.holdUpload = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();
      expect(find.byType(DriveOversizeUploadDialogView), findsOneWidget);

      // Something other than the batch removes the dialog route: a logout
      // navigation or a stray pop. PopScope does not stop a programmatic pop.
      Get.back();
      await _settleDialogRoute(tester);
      expect(find.byType(DriveOversizeUploadDialogView), findsNothing);

      // With no dialog, nothing blocks Send, so the batch must not keep running unseen.
      final row = setup.container.read(driveOversizeTransferProvider).single;
      expect(row.status, DriveOversizeTransferStatus.cancelled);
      expect(row.cancelToken.isCancelled, isTrue);

      hold.complete();
      await tester.pumpAndSettle();
      // The user never saw the batch end, so the one failure toast tells them.
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      setup.container.dispose();
    });

    testWidgets('a batch that outlived its dialog leaves the next batch dialog and rows alone', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'a.zip': link, 'b.zip': link});
      final holdFirst = Completer<void>();
      final holdSecond = Completer<void>();
      addTearDown(() {
        if (!holdFirst.isCompleted) holdFirst.complete();
        if (!holdSecond.isCompleted) holdSecond.complete();
      });

      setup.repository.holdUpload = holdFirst;
      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();
      Get.back();
      await _settleDialogRoute(tester);

      setup.repository.holdUpload = holdSecond;
      await setup.recovery.recover(_failure, _makeRequest([_makeFile('b.zip')]));
      await tester.pump();
      expect(find.byType(DriveOversizeUploadDialogView), findsOneWidget);

      // The first batch ends while the second is still uploading.
      holdFirst.complete();
      await _settleDialogRoute(tester);

      expect(find.byType(DriveOversizeUploadDialogView), findsOneWidget);
      expect(
        setup.container.read(driveOversizeTransferProvider).map((row) => row.fileName),
        ['b.zip'],
      );

      holdSecond.complete();
      await tester.pumpAndSettle();
      setup.container.dispose();
    });

    testWidgets('a batch that outlived its dialog and then fails leaves the next batch rows unfailed', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'b.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
      );
      final holdFirst = Completer<void>();
      final holdSecond = Completer<void>();
      addTearDown(() {
        if (!holdFirst.isCompleted) holdFirst.complete();
        if (!holdSecond.isCompleted) holdSecond.complete();
      });

      setup.repository.holdExchange = holdFirst;
      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();
      Get.back();
      await _settleDialogRoute(tester);

      setup.repository.holdExchange = holdSecond;
      // Another Drive server: the same one would share the first batch's exchange.
      setup.container.read(driveAttachmentUriValueProvider).value =
          Uri.parse('https://other.example.com');
      await setup.recovery.recover(_failure, _makeRequest([_makeFile('b.zip')]));
      await tester.pump();

      // The first batch's token exchange fails while the second batch is still waiting on its own.
      setup.repository.failExchange = true;
      holdFirst.complete();
      await _settleDialogRoute(tester);

      final row = setup.container.read(driveOversizeTransferProvider).single;
      expect(row.fileName, 'b.zip');
      expect(row.status, DriveOversizeTransferStatus.waiting);
      expect(find.byType(DriveOversizeUploadDialogView), findsOneWidget);

      setup.repository.failExchange = false;
      holdSecond.complete();
      await tester.pumpAndSettle();
      setup.container.dispose();
    });

    testWidgets('a running upload marks its row uploading and forwards its progress', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester);
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();
      expect(setup.container.read(driveOversizeTransferProvider).single.status,
          DriveOversizeTransferStatus.uploading);

      setup.repository.capturedTransfers.single.onProgress!(40, 100);

      final row = setup.container.read(driveOversizeTransferProvider).single;
      expect(row.sentBytes, 40);
      expect(row.status, DriveOversizeTransferStatus.uploading);
      hold.complete();
      await tester.pumpAndSettle();
      setup.container.dispose();
    });

    testWidgets('each row keeps its file mime type once its upload starts', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester);
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;
      final files = [_makeFile('a.zip'), _makeFile('notes.txt')];

      await setup.recovery.recover(_failure, _makeRequest(files));
      await tester.pump();

      final rows = setup.container.read(driveOversizeTransferProvider);
      expect(rows.map((row) => row.status), [
        DriveOversizeTransferStatus.uploading,
        DriveOversizeTransferStatus.waiting,
      ]);
      expect(rows.map((row) => row.mimeType), ['application/zip', 'text/plain']);
      expect(rows.map((row) => row.mimeType), files.map((file) => file.mimeType));
      hold.complete();
      await tester.pumpAndSettle();
      setup.container.dispose();
    });

    testWidgets('a row cancelled before its turn is never uploaded', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'a.zip': link, 'b.zip': link});
      final lastStatuses = _recordLastStatuses(setup.container);
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip'), _makeFile('b.zip')]));
      await tester.pump();
      final notifier = setup.container.read(driveOversizeTransferProvider.notifier);
      notifier.cancel(setup.container.read(driveOversizeTransferProvider)[1].taskId);
      hold.complete();
      await tester.pumpAndSettle();

      expect(setup.repository.capturedSpecs.map((spec) => spec.fileName), ['a.zip']);
      expect(lastStatuses(), {
        'a.zip': DriveOversizeTransferStatus.linked,
        'b.zip': DriveOversizeTransferStatus.cancelled,
      });
      expect(setup.toast.failureMessages, isEmpty);
      setup.container.dispose();
    });

    testWidgets('cancelling a row completes the cancel signal of its in-flight upload', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester);
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('c.zip')]));
      await tester.pump();

      final signal = setup.repository.capturedTransfers.single.cancelSignal!;
      var signalled = false;
      signal.then((_) => signalled = true);
      await tester.pump();
      expect(signalled, isFalse);

      setup.container.read(driveOversizeTransferProvider).single.cancelToken.cancel();
      await tester.pump();
      expect(signalled, isTrue);

      hold.complete();
      await tester.pumpAndSettle();
      setup.container.dispose();
    });

    testWidgets('a cancelled row stays cancelled, not failed', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'c.zip': _Failure.cancelled},
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );
      final lastStatuses = _recordLastStatuses(setup.container);
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;

      final result = await setup.recovery.recover(_failure, _makeRequest([_makeFile('c.zip')]));
      expect(result, isTrue);
      await tester.pump();
      // The user cancels; the transport then reports the cancel.
      setup.container.read(driveOversizeTransferProvider.notifier).cancel(
          setup.container.read(driveOversizeTransferProvider).single.taskId);
      hold.complete();
      await tester.pumpAndSettle();

      expect(lastStatuses(), {'c.zip': DriveOversizeTransferStatus.cancelled});
      expect(inserted, isEmpty);
      expect(setup.toast.failureMessages, isEmpty);
      // A cancel is the user's own doing, not an error to report.
      expect(logHandler.errorRecords, isEmpty);
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      setup.container.dispose();
    });

    testWidgets('a cancel while the share link is minted keeps the row cancelled when the link call then fails', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'c.zip': _Failure.shareLinkForbidden});
      final lastStatuses = _recordLastStatuses(setup.container);
      final hold = Completer<void>();
      setup.repository.holdShareLink = hold;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('c.zip')]));
      await tester.pump();
      setup.container.read(driveOversizeTransferProvider.notifier).cancel(
          setup.container.read(driveOversizeTransferProvider).single.taskId);
      hold.complete();
      await tester.pumpAndSettle();

      expect(lastStatuses(), {'c.zip': DriveOversizeTransferStatus.cancelled});
      expect(setup.toast.failureMessages, isEmpty);
      expect(logHandler.errorRecords, isEmpty);
      setup.container.dispose();
    });

    testWidgets('a cancel during the token check logs no error when the check then fails', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester);
      final lastStatuses = _recordLastStatuses(setup.container);
      final hold = Completer<void>();
      setup.repository
        ..holdCheck = hold
        ..checkError = _httpError(500);

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('c.zip')]));
      await tester.pump();
      expect(setup.repository.checkCallCount, 1);
      setup.container.read(driveOversizeTransferProvider.notifier).cancel(
          setup.container.read(driveOversizeTransferProvider).single.taskId);
      hold.complete();
      await tester.pumpAndSettle();

      expect(lastStatuses(), {'c.zip': DriveOversizeTransferStatus.cancelled});
      expect(setup.repository.capturedSpecs, isEmpty);
      expect(logHandler.errorRecords, isEmpty);
      setup.container.dispose();
    });

    for (final failure in [_Failure.uploadConflict, _Failure.shareLinkForbidden]) {
      testWidgets('${failure.name} on one file: that row fails, the others still reach the editor, one failure toast', (tester) async {
        final inserted = <String>[];
        final setup = await _setUpRecovery(
          tester,
          outcomesByFileName: {
            'one.zip': Uri.parse('https://drive.example.com/public?sharecode=one'),
            'bad.zip': failure,
            'two.zip': Uri.parse('https://drive.example.com/public?sharecode=two'),
          },
          insertHtml: (html) async {
            inserted.add(html);
            return true;
          },
        );
        final lastStatuses = _recordLastStatuses(setup.container);

        await setup.recovery.recover(
          _failure,
          _makeRequest([_makeFile('one.zip'), _makeFile('bad.zip'), _makeFile('two.zip')]),
        );
        await tester.pumpAndSettle();

        expect(inserted, hasLength(1));
        expect(inserted.single, contains('sharecode=one'));
        expect(inserted.single, contains('sharecode=two'));
        expect(inserted.single, isNot(contains('bad.zip')));
        expect(lastStatuses(), {
          'one.zip': DriveOversizeTransferStatus.linked,
          'bad.zip': DriveOversizeTransferStatus.failed,
          'two.zip': DriveOversizeTransferStatus.linked,
        });
        final error = logHandler.errorRecords.single;
        expect(error.rawMessage, startsWith('DriveOversizeAttachmentRecovery::_uploadOne'));
        expect(error.exception, isA<DioException>());
        expect(error.stackTrace, isNotNull);
        expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
        expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
        expect(Get.isDialogOpen, isNot(true));
        setup.container.dispose();
      });
    }

    testWidgets('a file with no readable source fails only its own row', (tester) async {
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {
          'one.zip': Uri.parse('https://drive.example.com/public?sharecode=one'),
          'two.zip': Uri.parse('https://drive.example.com/public?sharecode=two'),
        },
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );
      final lastStatuses = _recordLastStatuses(setup.container);

      await setup.recovery.recover(
        _failure,
        _makeRequest([
          _makeFile('one.zip'),
          const FilePlaceholderInfo(fileName: 'empty.zip', fileSize: 100),
          _makeFile('two.zip'),
        ]),
      );
      await tester.pumpAndSettle();

      // The body is built before any request, so the empty file never reaches Drive.
      expect(setup.repository.capturedSpecs.map((spec) => spec.fileName), ['one.zip', 'two.zip']);
      expect(lastStatuses(), {
        'one.zip': DriveOversizeTransferStatus.linked,
        'empty.zip': DriveOversizeTransferStatus.failed,
        'two.zip': DriveOversizeTransferStatus.linked,
      });
      expect(inserted.single, contains('sharecode=one'));
      expect(inserted.single, contains('sharecode=two'));
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      setup.container.dispose();
    });

    testWidgets('an editor that throws still closes the dialog and clears the batch', (tester) async {
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
        insertHtml: (_) async => throw StateError('editor gone'),
      );

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pumpAndSettle();

      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      expect(Get.isDialogOpen, isNot(true));
      final error = logHandler.errorRecords.single;
      expect(error.rawMessage, startsWith('DriveOversizeAttachmentRecovery::_insertLinks'));
      expect(error.exception, isA<StateError>());
      expect(error.stackTrace, isNotNull);
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      setup.container.dispose();
    });

    testWidgets('an editor that refuses the links shows one failure toast', (tester) async {
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x')},
        insertHtml: (_) async => false,
      );
      final lastStatuses = _recordLastStatuses(setup.container);

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pumpAndSettle();

      expect(lastStatuses(), {'a.zip': DriveOversizeTransferStatus.linked});
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      expect(logHandler.errorRecords, isEmpty);
      expect(
        logHandler.records.where((record) => record.level == Level.trace).map((record) => record.rawMessage),
        contains('DriveOversizeAttachmentRecovery::_insertLinks: editor refused'),
      );
      setup.container.dispose();
    });

    testWidgets('a web blob source sends no body and nests the url in extra', (tester) async {
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'a.zip': link});

      await setup.recovery.recover(
        _failure,
        _makeRequest([_makeFile('a.zip', sourceUrl: 'blob:x')]),
      );
      await tester.pumpAndSettle();

      final source = setup.repository.capturedSpecs.single.source;
      // Bytes leave via the blob adapter, which keys on this exact extra shape.
      expect(source.requestData, isNull);
      final uploadExtra =
          source.dioExtra[UploadRequestExtra.uploadAttachmentKey] as Map;
      expect(uploadExtra[UploadRequestExtra.sourceUrlKey], 'blob:x');
      setup.container.dispose();
    });

    testWidgets('a runner-level failure fails every unsettled row', (tester) async {
      // No OIDC token: the runner throws before any per-file try/catch.
      final setup = await _setUpRecovery(tester, oidcToken: null);
      final lastStatuses = _recordLastStatuses(setup.container);

      final result = await setup.recovery.recover(
        _failure,
        _makeRequest([_makeFile('a.zip'), _makeFile('b.zip')]),
      );
      expect(result, isTrue);
      await tester.pumpAndSettle();

      expect(setup.repository.capturedSpecs, isEmpty);
      expect(lastStatuses(), {
        'a.zip': DriveOversizeTransferStatus.failed,
        'b.zip': DriveOversizeTransferStatus.failed,
      });
      final error = logHandler.errorRecords.single;
      expect(error.rawMessage, startsWith('DriveOversizeAttachmentRecovery::_runUploads'));
      expect(error.exception, isA<WorkplaceTokenUnavailableException>());
      expect(error.stackTrace, isNotNull);
      expect(setup.toast.failureMessages, [setup.appLocalizations.driveOversizeUploadFailed]);
      expect(setup.container.read(driveOversizeTransferProvider), isEmpty);
      setup.container.dispose();
    });

    testWidgets('a runner-level failure keeps a row the user already cancelled', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final setup = await _setUpRecovery(tester);
      final lastStatuses = _recordLastStatuses(setup.container);
      final hold = Completer<void>();
      setup.repository
        ..holdExchange = hold
        ..failExchange = true;

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip'), _makeFile('b.zip')]));
      await tester.pump();
      setup.container.read(driveOversizeTransferProvider.notifier).cancel(
          setup.container.read(driveOversizeTransferProvider).first.taskId);
      hold.complete();
      await tester.pumpAndSettle();

      expect(lastStatuses(), {
        'a.zip': DriveOversizeTransferStatus.cancelled,
        'b.zip': DriveOversizeTransferStatus.failed,
      });
      setup.container.dispose();
    });

    testWidgets('a dead session during an upload stops the batch and goes to the urgent handler', (tester) async {
      final dashboard = _FakeDashboardController();
      Get.put<MailboxDashBoardController>(dashboard);
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'a.zip': RefreshTokenFailedException()});

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip'), _makeFile('b.zip')]));
      await tester.pumpAndSettle();

      expect(dashboard.urgentExceptions.single, isA<RefreshTokenFailedException>());
      expect(setup.repository.capturedSpecs, hasLength(1));
      expect(setup.toast.failureMessages, isEmpty);
      setup.container.dispose();
    });

    testWidgets('a session that dies after a linked file still inserts that link', (tester) async {
      final dashboard = _FakeDashboardController();
      Get.put<MailboxDashBoardController>(dashboard);
      final inserted = <String>[];
      final setup = await _setUpRecovery(
        tester,
        outcomesByFileName: {
          'a.zip': Uri.parse('https://drive.example.com/public?sharecode=x'),
          'b.zip': RefreshTokenFailedException(),
        },
        insertHtml: (html) async {
          inserted.add(html);
          return true;
        },
      );

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip'), _makeFile('b.zip')]));
      await tester.pumpAndSettle();

      expect(inserted.single, contains('sharecode=x'));
      expect(dashboard.urgentExceptions.single, isA<RefreshTokenFailedException>());
      setup.container.dispose();
    });

    testWidgets('a dead session during the token exchange goes to the urgent handler, not the toast', (tester) async {
      final dashboard = _FakeDashboardController();
      Get.put<MailboxDashBoardController>(dashboard);
      final setup = await _setUpRecovery(
        tester,
        oidcRefreshTrigger: () async => throw RefreshTokenFailedException(),
      );
      setup.repository.staleExchange = true;
      final lastStatuses = _recordLastStatuses(setup.container);

      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pumpAndSettle();

      expect(setup.repository.capturedSpecs, isEmpty);
      expect(lastStatuses(), {'a.zip': DriveOversizeTransferStatus.failed});
      expect(dashboard.urgentExceptions.single, isA<RefreshTokenFailedException>());
      expect(setup.toast.failureMessages, isEmpty);
      expect(Get.isDialogOpen, isNot(true));
      setup.container.dispose();
    });

    testWidgets('a second oversize batch while one runs is denied with a busy warning toast and leaves the running batch alone', (tester) async {
      Get.put<MailboxDashBoardController>(_FakeDashboardController());
      final appToast = _FakeAppToast();
      Get.put<AppToast>(appToast);
      final link = Uri.parse('https://drive.example.com/public?sharecode=x');
      final setup = await _setUpRecovery(tester, outcomesByFileName: {'a.zip': link, 'b.zip': link});
      final hold = Completer<void>();
      setup.repository.holdUpload = hold;
      await setup.recovery.recover(_failure, _makeRequest([_makeFile('a.zip')]));
      await tester.pump();

      final second = await setup.recovery.recover(_failure, _makeRequest([_makeFile('b.zip')]));
      await tester.pump();

      expect(second, isTrue);
      expect(appToast.warningMessages, [setup.appLocalizations.driveOversizeUploadBusy]);
      expect(setup.container.read(driveOversizeTransferProvider).map((row) => row.fileName), ['a.zip']);
      expect(setup.repository.capturedSpecs.map((spec) => spec.fileName), ['a.zip']);
      hold.complete();
      await tester.pumpAndSettle();
      expect(appToast.warningMessages, [setup.appLocalizations.driveOversizeUploadBusy]);
      expect(setup.toast.failureMessages, isEmpty);
      setup.container.dispose();
    });
  });
}
