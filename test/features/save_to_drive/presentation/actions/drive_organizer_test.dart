import 'dart:async';

import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_drive_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/email_results_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/lookup_answer_batch.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_in_run.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/drive_organizer.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/save_to_drive_results_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/data/transport/workplace_access_session.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../notifier/drive_save_session_fakes.dart';

class _MoveClient extends Fake implements DriveIntentClient {
  final outcomes = <DriveMoveOutcome>[];
  final configs = <WorkplaceMoveIntentConfig>[];
  Completer<void>? gate;

  @override
  Future<DriveMoveOutcome> move(
    BuildContext context,
    WorkplaceAccessSession session,
    Uri platformUrl,
    WorkplaceMoveIntentConfig config,
  ) async {
    configs.add(config);
    await gate?.future;
    return outcomes.removeAt(0);
  }
}

class _ThrowingRunner extends Fake implements WorkplaceAccessModeRunner {
  @override
  Future<T> runSession<T>(Uri platformUrl, BridgePolicy bridgePolicy, WorkplaceSessionBody<T> body) =>
      Future.error(StateError('token exchange failed'));
}

class _Toasts extends Fake implements AppToast {
  final successes = <String>[];
  final errors = <({String message, String? actionName, Function? onActionClick})>[];

  @override
  void showToastSuccessMessage(
    BuildContext context,
    String message, {
    Color? leadingSVGIconColor,
    String? leadingSVGIcon,
    Duration? duration,
  }) => successes.add(message);

  @override
  void showToastMessage(
    BuildContext context,
    String message, {
    String? actionName,
    Function? onActionClick,
    Widget? actionIcon,
    Widget? leadingIcon,
    String? leadingSVGIcon,
    Color? leadingSVGIconColor,
    double? maxWidth,
    bool infinityToast = false,
    Color? backgroundColor,
    Color? textColor,
    Color? textActionColor,
    TextStyle? textStyle,
    EdgeInsets? padding,
    TextAlign? textAlign,
    Duration? duration,
  }) => errors.add((message: message, actionName: actionName, onActionClick: onActionClick));
}

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  const first = DriveStoredFile(fileId: 'f1', dirId: 'saved-dir');
  const second = DriveStoredFile(fileId: 'f2', dirId: 'saved-dir');
  const movedFirst = DriveStoredFile(fileId: 'f1', dirId: 'new-dir', path: '/Docs/Mail/a.pdf');

  late ProviderContainer container;
  late _MoveClient client;
  late _Toasts toasts;
  late List<SavedInRun> saved;
  late BuildContext context;

  SaveToDriveResultsNotifier results() => container.read(saveToDriveResultsProvider.notifier);

  Future<void> pumpHost(WidgetTester tester, {Brightness brightness = Brightness.light}) async {
    await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Builder(builder: (c) {
            context = c;
            return const SizedBox.shrink();
          }),
        ),
      );
    await tester.pumpAndSettle();
  }

  DriveOrganizer organizer() => DriveOrganizer(
        client: client,
        runner: FakeWorkplaceAccessModeRunner(),
        results: results(),
        platformUrl: Uri.https('drive.example.com'),
      );

  setUp(() {
    client = _MoveClient();
    toasts = _Toasts();
    Get.put<AppToast>(toasts);
    container = ProviderContainer.test();
    container.read(activeAccountProvider.notifier).applySession(account.session);
    final scope = EmailResultsScope(
      accountId: account.accountId,
      emailKey: 'k:email-1',
      generation: results().generation,
    );
    saved = [
      SavedInRun.of(scope, 'blob-1', const DriveUploadSaved(first))!,
      SavedInRun.of(scope, 'blob-2', const DriveUploadSavedUnreferenced(second))!,
    ];
    for (final item in saved) {
      results().writeSaveOutcome(item.scope, item.blobId, item.movedTo(item.file, DateTime(2026)));
    }
  });

  tearDown(Get.reset);

  testWidgets('sends the saved file IDs and the first folder, with the Save to label', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveCancelled());

    await organizer().organize(context, saved);

    final config = client.configs.single;
    expect(config.fileIds, ['f1', 'f2']);
    expect(config.defaultDirId, 'saved-dir');
    expect(config.confirmLabel, 'Save to');
    expect(config.theme, WorkplaceTheme.light);
  });

  testWidgets('uses the dark Drive theme in a dark app', (tester) async {
    await pumpHost(tester, brightness: Brightness.dark);
    client.outcomes.add(const DriveMoveCancelled());

    await organizer().organize(context, saved);

    expect(client.configs.single.theme, WorkplaceTheme.dark);
  });

  testWidgets('done stores the moved file, keeps the result kind and shows the folder', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveDone([movedFirst]));

    await organizer().organize(context, saved);

    expect(toasts.successes, ['Moved to /Docs/Mail']);
    expect(
      results().resultOf('k:email-1', 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file, 'file', movedFirst),
    );
    expect(
      results().resultOf('k:email-1', 'blob-2'),
      isA<BlobSavedUnreferencedResult>().having((r) => r.file, 'file', second),
    );    container.dispose(); // the store's eviction timers must not outlive the test
  });

  testWidgets('done without a path shows the plain moved text', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveDone([DriveStoredFile(fileId: 'f1', dirId: 'new-dir')]));

    await organizer().organize(context, saved);

    expect(toasts.successes, ['Moved in Drive']);
    container.dispose();
  });

  testWidgets('done with no files shows the plain moved text and keeps the stored files', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveDone([]));

    await organizer().organize(context, saved);

    expect(toasts.successes, ['Moved in Drive']);
    expect(
      results().resultOf('k:email-1', 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file, 'file', first),
    );
    container.dispose();
  });

  testWidgets('done on a file at the Drive root shows the plain moved text', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveDone([DriveStoredFile(fileId: 'f1', dirId: 'root', path: '/a.pdf')]));

    await organizer().organize(context, saved);

    expect(toasts.successes, ['Moved in Drive']);
    container.dispose();
  });

  testWidgets('a session that cannot start shows Retry and a later tap opens Organize', (tester) async {
    await pumpHost(tester);
    final failing = DriveOrganizer(
      client: client,
      runner: _ThrowingRunner(),
      results: results(),
      platformUrl: Uri.https('drive.example.com'),
    );

    await failing.organize(context, saved);

    final failure = toasts.errors.single;
    expect(failure.message, 'Could not open Organize');
    expect(failure.actionName, 'Retry');
    expect(client.configs, isEmpty);

    client.outcomes.add(const DriveMoveCancelled());
    await organizer().organize(context, saved);
    expect(client.configs, hasLength(1));
    container.dispose();
  });

  testWidgets('cancel changes nothing and shows nothing', (tester) async {
    await pumpHost(tester);
    client.outcomes.add(const DriveMoveCancelled());

    await organizer().organize(context, saved);

    expect(toasts.successes, isEmpty);
    expect(toasts.errors, isEmpty);
    expect(
      results().resultOf('k:email-1', 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file, 'file', first),
    );
  });

  testWidgets('a failure shows Retry, and Retry opens Organize again with the same files', (tester) async {
    await pumpHost(tester);
    client.outcomes.addAll([DriveMoveFailed(StateError('boom')), const DriveMoveCancelled()]);

    await organizer().organize(context, saved);

    final failure = toasts.errors.single;
    expect(failure.message, 'Could not open Organize');
    expect(failure.actionName, 'Retry');
    failure.onActionClick!();
    await tester.pump();
    expect(client.configs.map((c) => c.fileIds), [['f1', 'f2'], ['f1', 'f2']]);
  });

  testWidgets('a done answer Mail cannot read does not say Organize could not open', (tester) async {
    await pumpHost(tester);
    // What the MOVE launcher returns when Drive answered done with a document it cannot parse.
    client.outcomes.add(const DriveMoveDoneUnreadable(FormatException('MOVE result entry has no id')));

    await organizer().organize(context, saved);

    expect(toasts.successes, ['Moved in Drive']);
    expect(toasts.errors, isEmpty);
    expect(
      results().resultOf('k:email-1', 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file, 'file', first),
    );
  });

  testWidgets('done keeps the email\'s LOOKUP time and leaves blobs it did not move', (tester) async {
    await pumpHost(tester);
    final scope = saved.first.scope;
    final lookupAt = DateTime.now();
    results().writeLookup(
      scope,
      LookupAnswerBatch(fileIdByBlobId: const {'blob-3': 'f3'}, startedAt: lookupAt, answeredAt: lookupAt),
    );
    client.outcomes.add(const DriveMoveDone([movedFirst]));

    await organizer().organize(context, saved);

    expect(results().isLookupFresh(scope.emailKey, lookupAt), isTrue);
    expect(results().resultOf(scope.emailKey, 'blob-3'), isA<BlobFoundResult>());
    container.dispose();
  });

  testWidgets('a host gone when MOVE ends shows nothing but still records the moved files', (tester) async {
    await pumpHost(tester);
    client.gate = Completer<void>();
    client.outcomes.add(const DriveMoveDone([movedFirst]));

    final open = organizer().organize(context, saved);
    await tester.pumpWidget(const SizedBox.shrink());
    client.gate!.complete();
    await open;

    expect(toasts.successes, isEmpty);
    expect(
      results().resultOf('k:email-1', 'blob-1'),
      isA<BlobSavedResult>().having((r) => r.file, 'file', movedFirst),
    );
    container.dispose();
  });

  testWidgets('done after the store was cleared writes nothing', (tester) async {
    await pumpHost(tester);
    client.gate = Completer<void>();
    client.outcomes.add(const DriveMoveDone([movedFirst]));

    final open = organizer().organize(context, saved);
    // Another account is shown while the picker is open: the store is cleared.
    expect(container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId), isTrue);
    client.gate!.complete();
    await open;

    expect(results().resultOf('k:email-1', 'blob-1'), isNull);
    container.dispose();
  });

  testWidgets('a pill from another account opens nothing', (tester) async {
    await pumpHost(tester);
    final other = SavedInRun(
      scope: EmailResultsScope(
        accountId: DelegationFixtures.bobAccountId,
        emailKey: 'k:email-1',
        generation: results().generation,
      ),
      blobId: 'blob-1',
      file: first,
      unreferenced: false,
    );

    await organizer().organize(context, [other]);

    expect(client.configs, isEmpty);
  });

  testWidgets('a second tap while Organize is open opens nothing, and a later tap opens it again', (tester) async {
    await pumpHost(tester);
    final gate = client.gate = Completer<void>();
    client.outcomes.addAll(const [DriveMoveCancelled(), DriveMoveCancelled()]);

    final open = organizer().organize(context, saved);
    await organizer().organize(context, saved);
    gate.complete();
    await open;
    expect(client.configs, hasLength(1));

    client.gate = null;
    await organizer().organize(context, saved);
    expect(client.configs, hasLength(2));
  });

  testWidgets('nothing saved opens nothing', (tester) async {
    await pumpHost(tester);

    await organizer().organize(context, const []);

    expect(client.configs, isEmpty);
  });
}
