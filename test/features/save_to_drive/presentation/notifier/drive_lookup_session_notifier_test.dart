import 'dart:async';

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_lookup_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_lookup_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/domain/entity/drive_lookup_answer.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:dio/dio.dart';

import '../../../../fixtures/capturing_log_handler.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import 'drive_save_session_fakes.dart';

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final lookupProvider = driveLookupSessionProvider(
    DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
  );

  DriveLookupTarget targetOf({bool keyword = true}) => DriveLookupTarget(
        session: account.session,
        accountId: account.accountId,
        emailId: EmailId(Id('email-1')),
        blobIds: [Id('blob-1'), Id('blob-2')],
        keywords: keyword ? {savedToDriveKeyword: true} : null,
      );

  late ProviderContainer container;
  late FakeDriveIntentClient client;
  late FakeKeywordEmailRepository keywordRepository;
  late DriveLookupSession lookup;
  late ProviderSubscription<Set<String>> view;

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  BlobDriveResult? resultOf(String blobId) => container
      .read(saveToDriveResultsProvider.notifier)
      .resultOf(targetOf().emailKey, blobId);

  DriveLookupAnswered answered(Map<String, String?> byBlobId) => DriveLookupAnswered({
        for (final entry in byBlobId.entries)
          '${account.accountId.id.value}:email-1:${entry.key}': entry.value,
      }, const {});

  setUp(() {
    client = FakeDriveIntentClient();
    keywordRepository = FakeKeywordEmailRepository();
    container = ProviderContainer.test(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        savedToDriveKeywordRepositoryProvider.overrideWithValue(keywordRepository),
        blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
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
    view = container.listen(lookupProvider, (_, _) {});
    lookup = container.read(lookupProvider.notifier);
  });

  test('does not run without the keyword', () async {
    lookup.onOpen(targetOf(keyword: false));
    await flush();

    expect(client.lookedUp, isEmpty);
  });

  test('stores hits and nulls', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1', 'blob-2': null})));

    lookup.onOpen(targetOf());
    await flush();

    expect(resultOf('blob-1'), isA<BlobFoundResult>().having((r) => r.fileId, 'id', 'file-1'));
    expect(resultOf('blob-2'), isNull);
  });

  test('marks the email running until the answer arrives', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null})));

    lookup.onOpen(targetOf());
    expect(container.read(lookupProvider), {targetOf().emailKey});
    await flush();

    expect(container.read(lookupProvider), isEmpty);
  });

  test('an answer leaves a blob that is saving alone', () async {
    final pending = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = pending.future;
    final saveProvider = driveSaveSessionProvider(
      DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
    );
    container.listen(saveProvider, (_, _) {});
    container.read(saveProvider.notifier).saveOne(makeSaveTarget(account, 'blob-1'));
    await flush();
    lookup.register(targetOf());
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-9', 'blob-2': 'file-2'})));

    await lookup.ensure(targetOf().emailKey, force: true);

    expect(resultOf('blob-1'), isNull);
    expect(resultOf('blob-2'), isA<BlobFoundResult>());
  });

  test('reuses a fresh answer, also an all-null one', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null, 'blob-2': null})));
    lookup.onOpen(targetOf());
    await flush();

    lookup.onOpen(targetOf());
    await flush();

    expect(client.lookedUp, hasLength(1));
  });

  test('a partial answer does not make the unanswered blob fresh', () async {
    final prefix = '${account.accountId.id.value}:email-1:';
    client.lookupAnswers
      ..add(Future.value(DriveLookupAnswered(
        {'${prefix}blob-1': null},
        {'${prefix}blob-2': DriveLookupGap.timeout},
      )))
      ..add(Future.value(answered({'blob-2': 'file-2'})));
    lookup.onOpen(targetOf());
    await flush();

    lookup.onOpen(targetOf());
    await flush();

    expect(client.lookedUp, hasLength(2));
    expect(resultOf('blob-2'), isA<BlobFoundResult>());
  });

  test('shares one running LOOKUP between callers', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);

    lookup.onOpen(targetOf());
    final second = lookup.ensure(targetOf().emailKey);
    pending.complete(answered({'blob-1': null}));
    await second;

    expect(client.lookedUp, hasLength(1));
    expect(client.lookedUp.single.map((r) => r.blobId), ['blob-1', 'blob-2']);
  });

  test('marks LOOKUP unsupported and keeps the answer empty', () async {
    client.lookupAnswers.add(Future.value(const DriveLookupUnsupported()));

    lookup.onOpen(targetOf());
    await flush();

    expect(container.read(saveToDriveSupportProvider), {WorkplaceAction.lookup});
    expect(resultOf('blob-1'), isNull);
  });

  test('a LOOKUP with no answer leaves state and stays stale', () async {
    client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {
      'x': DriveLookupGap.timeout,
    })));
    lookup.onOpen(targetOf());
    await flush();
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1'})));

    await lookup.ensure(targetOf().emailKey);

    expect(client.lookedUp, hasLength(2));
    expect(resultOf('blob-1'), isA<BlobFoundResult>());
  });

  test('a hit sets the keyword once when the email lacks it', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1'})));
    lookup.register(targetOf(keyword: false));

    await lookup.ensure(targetOf().emailKey);
    await flush();

    expect(keywordRepository.markedEmailIds, [EmailId(Id('email-1'))]);
  });

  test('a refused keyword write logs a warning and is tried only once', () async {
    final logHandler = CapturingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logHandler);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    final target = targetOf(keyword: false);
    keywordRepository.error = ForbiddenMethodResponse();
    client.lookupAnswers.addAll(List.filled(
      2,
      Future.value(answered({'blob-1': 'file-1'})),
    ));
    lookup.register(target);

    await lookup.ensure(target.emailKey);
    await flush();
    await lookup.ensure(target.emailKey, force: true);
    await flush();

    expect(client.lookedUp, hasLength(2));
    expect(keywordRepository.markedEmailIds, [target.emailId]);
    expect(logHandler.errorRecords, isEmpty);
    expect(logHandler.warningRecords.single.rawMessage,
        startsWith('DriveLookupSession::markSavedToDrive: refused:'));
  });

  test('a failed keyword write keeps the result', () async {
    keywordRepository.error = Exception('set failed');
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1'})));
    lookup.register(targetOf(keyword: false));

    await lookup.ensure(targetOf().emailKey);
    await flush();

    expect(resultOf('blob-1'), isA<BlobFoundResult>());
  });

  test('an answer after the store was cleared is dropped', () async {
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    lookup.onOpen(targetOf());

    final activeAccount = container.read(activeAccountProvider.notifier);
    activeAccount.clear();
    activeAccount.applySession(account.session);
    pending.complete(answered({'blob-1': 'file-1'}));
    await flush();

    expect(resultOf('blob-1'), isNull);
  });

  test('leaving the view cuts the running LOOKUP', () async {
    client.lookupAnswers.add(Completer<DriveLookupAnswer>().future);
    lookup.onOpen(targetOf());
    await flush();

    container.invalidate(lookupProvider);

    expect(client.cancelSignal!.isCancelled, isTrue);
  });

  for (final (name, error) in [
    ('offline', const NoNetworkError()),
    ('a failed token exchange', WorkplaceExchangeTokenException()),
    ('a dropped connection', DioException(requestOptions: RequestOptions())),
  ]) {
    test('a LOOKUP that cannot reach Drive ($name) logs a warning, not an error', () async {
      final logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
      addTearDown(AppLoggerRegistry.instance.resetForTesting);
      client.lookupAnswers.add(Future<DriveLookupAnswer>.error(error));

      lookup.onOpen(targetOf());
      await flush();

      expect(container.read(lookupProvider), isEmpty);
      expect(logHandler.errorRecords, isEmpty);
    });
  }

  test('does not run when the email has no attachment Drive can reference', () async {
    lookup.onOpen(DriveLookupTarget(
      session: account.session,
      accountId: account.accountId,
      emailId: EmailId(Id('email-1')),
      blobIds: const [],
      keywords: {savedToDriveKeyword: true},
    ));
    await flush();

    expect(client.lookedUp, isEmpty);
    expect(container.read(lookupProvider), isEmpty);
  });

  test('does not run once Drive said LOOKUP is unsupported', () async {
    final unsupported = ProviderContainer.test(overrides: [
      driveIntentClientProvider.overrideWithValue(client),
      workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
      savedToDriveKeywordRepositoryProvider.overrideWithValue(keywordRepository),
      saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
        account: account,
        platformUrl: Uri.https('drive.example.com'),
        unsupported: const {WorkplaceAction.lookup},
      )),
    ]);
    unsupported.listen(lookupProvider, (_, _) {});

    unsupported.read(lookupProvider.notifier).onOpen(targetOf());
    await flush();

    expect(client.lookedUp, isEmpty);
  });

  test('an answer that arrives after leaving the view is dropped quietly', () async {
    final logHandler = CapturingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logHandler);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
    final pending = Completer<DriveLookupAnswer>();
    client.lookupAnswers.add(pending.future);
    lookup.onOpen(targetOf());
    await flush();

    view.close();
    await flush();
    pending.complete(answered({'blob-1': 'file-1'}));
    await flush();

    expect(resultOf('blob-1'), isNull);
    expect(logHandler.errorRecords, isEmpty);
  });

  test('a LOOKUP Drive answered nothing for leaves no store entry', () async {
    client.lookupAnswers.add(Future.value(const DriveLookupAnswered({}, {
      'x': DriveLookupGap.timeout,
    })));

    lookup.onOpen(targetOf());
    await flush();

    expect(container.read(saveToDriveResultsProvider), isNot(contains(targetOf().emailKey)));
  });

  test('an all-null answer does not set the keyword', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': null, 'blob-2': null})));
    lookup.register(targetOf(keyword: false));

    await lookup.ensure(targetOf().emailKey);
    await flush();

    expect(keywordRepository.markedEmailIds, isEmpty);
  });

  test('a hit does not set the keyword the email already has', () async {
    client.lookupAnswers.add(Future.value(answered({'blob-1': 'file-1'})));

    lookup.onOpen(targetOf());
    await flush();

    expect(keywordRepository.markedEmailIds, isEmpty);
  });

  test('a keyword write that failed for a transient reason is sent again on the next hit', () async {
    keywordRepository.nextError = Exception('set failed');
    client.lookupAnswers.addAll(List.filled(2, Future.value(answered({'blob-1': 'file-1'}))));
    lookup.register(targetOf(keyword: false));

    await lookup.ensure(targetOf().emailKey);
    await flush();
    await lookup.ensure(targetOf().emailKey, force: true);
    await flush();

    expect(keywordRepository.markedEmailIds, hasLength(2));
  });
}
