import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_activity.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_progress_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/notifier/drive_save_session_notifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_chip_state_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_all_to_drive_button.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

import '../../../../fixtures/delegation_fixtures.dart';

final _account = ActiveAccount.personal(DelegationFixtures.session());
final _email = PresentationEmail(id: EmailId(Id('email-1')));
final _emailKey = '${_account.accountId.id.value}:email-1';
final _scopeKey = DriveSaveScopeKey(accountId: _account.accountId, anchorId: 'view-1');
final _progressProvider = driveSaveProgressProvider(_scopeKey);
final _attachments = [
  Attachment(blobId: Id('blob-1')),
  Attachment(blobId: Id('blob-2')),
  Attachment(blobId: Id('blob-3')),
];
final _idleButton = find.byTooltip('Save all to Drive');
final _stopButton = find.byTooltip('Stop saving');

void main() {
  _visibilityTests();
  _saveTests();
  _runningQueueTests();
}

void _visibilityTests() {
  testWidgets('hides when only one attachment has a blob ID', (tester) async {
    await _pump(tester, attachments: [_attachments.first, Attachment()]);

    expect(_idleButton, findsNothing);
  });

  testWidgets('hides when only one attachment has a Drive reference within the length limit', (tester) async {
    await _pump(tester, attachments: [_attachments.first, Attachment(blobId: Id('b' * 250))]);

    expect(_idleButton, findsNothing);
  });

  testWidgets('shows with two eligible attachments', (tester) async {
    await _pump(tester);

    expect(_idleButton, findsOneWidget);
  });

  testWidgets('hides when every eligible attachment is saved', (tester) async {
    await _pump(tester, savedBlobs: {'blob-1', 'blob-2'});

    expect(_idleButton, findsNothing);
  });

  testWidgets('hides when Drive UI is unavailable', (tester) async {
    await _pump(tester, available: false);

    expect(_idleButton, findsNothing);
  });

  testWidgets('hides when UPLOAD is unsupported', (tester) async {
    await _pump(tester, uploadUnsupported: true);

    expect(_idleButton, findsNothing);
  });

  testWidgets('hides outside a save scope', (tester) async {
    await _pump(tester, inScope: false);

    expect(_idleButton, findsNothing);
  });
}

void _saveTests() {
  testWidgets('passes all eligible targets to the save session', (tester) async {
    final session = _RecordingSaveSession();
    await _pump(
      tester,
      attachments: [..._attachments, Attachment()],
      savedBlobs: {'blob-1'},
      session: session,
    );

    await tester.tap(_idleButton);

    expect(session.saves.single, [
      for (final attachment in _attachments)
        SaveToDriveTarget(
          session: _account.session,
          accountId: _account.accountId,
          emailId: _email.id!,
          attachment: attachment,
        ),
    ]);
  });

  testWidgets('shows progress updates for the email while all chips are saved', (tester) async {
    final progress = await _pump(
      tester,
      attachments: _attachments,
      savedBlobs: {'blob-1', 'blob-2', 'blob-3'},
      progress: const SaveQueueProgress(done: 0, total: 3),
    );

    expect(find.text('0/3'), findsOneWidget);

    progress.publish({_emailKey: const SaveQueueProgress(done: 1, total: 4)});
    await tester.pump();

    expect(find.text('0/3'), findsNothing);
    expect(find.text('1/4'), findsOneWidget);
  });

  testWidgets('busy button exposes Stop saving and stops the current email', (tester) async {
    final session = _RecordingSaveSession();
    await _pump(
      tester,
      session: session,
      progress: const SaveQueueProgress(done: 0, total: 2),
    );

    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      expect(find.bySemanticsLabel('Stop saving'), findsOneWidget);
      await tester.tap(_stopButton);
    } finally {
      semantics.dispose();
    }

    expect(session.stops, [_emailKey]);
    expect(session.saves, isEmpty);
  });
}

void _runningQueueTests() {
  testWidgets('stays idle while another email of the view has a queue', (tester) async {
    final progress = await _pump(tester);

    progress.publish({
      '${_account.accountId.id.value}:email-2': const SaveQueueProgress(done: 0, total: 2),
    });
    await tester.pump();

    expect(_idleButton, findsOneWidget);
    expect(_stopButton, findsNothing);
  });

  testWidgets('shows the save icon when idle and the stop icon during a run', (tester) async {
    final progress = await _pump(tester);
    expect(_shownIcons(tester), [ImagePaths().icCloudPlus]);

    progress.publish({_emailKey: const SaveQueueProgress(done: 0, total: 2)});
    await tester.pump();

    expect(_shownIcons(tester), [ImagePaths().icStopSaving]);
  });

  testWidgets('keeps Stop saving when UPLOAD is unsupported during a run', (tester) async {
    final session = _RecordingSaveSession();
    await _pump(
      tester,
      uploadUnsupported: true,
      session: session,
      progress: const SaveQueueProgress(done: 1, total: 2),
    );

    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(_stopButton);

    expect(session.stops, [_emailKey]);
  });
}

List<String> _shownIcons(WidgetTester tester) => tester
    .widgetList<SvgPicture>(find.byType(SvgPicture))
    .map((icon) => (icon.bytesLoader as SvgAssetLoader).assetName)
    .toList();

Future<DriveSaveProgress> _pump(
  WidgetTester tester, {
  List<Attachment>? attachments,
  bool available = true,
  bool inScope = true,
  bool uploadUnsupported = false,
  Set<String> savedBlobs = const {},
  _RecordingSaveSession? session,
  SaveQueueProgress? progress,
}) async {
  final container = ProviderContainer(
    overrides: [
      saveToDriveAvailabilityProvider.overrideWithValue(available
          ? SaveToDriveAvailability(
              account: _account,
              platformUrl: Uri.parse('https://drive.example.com'),
              unsupported: uploadUnsupported ? const {WorkplaceAction.upload} : const {},
            )
          : SaveToDriveAvailability.empty),
      saveToDriveChipStateProvider.overrideWith(
        (ref, args) => savedBlobs.contains(args.$2.blobId)
            ? LinagoraAttachmentDriveState.saved
            : LinagoraAttachmentDriveState.idle,
      ),
      driveSaveSessionProvider(_scopeKey)
          .overrideWith(() => session ?? _RecordingSaveSession()),
    ],
  );
  addTearDown(container.dispose);
  container.listen(_progressProvider, (_, _) {});
  final progressNotifier = container.read(_progressProvider.notifier);
  if (progress != null) progressNotifier.publish({_emailKey: progress});

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        home: Scaffold(
          body: DriveSaveScope(
            scopeKey: inScope ? _scopeKey : null,
            child: SaveAllToDriveButton(
              email: _email,
              attachments: attachments ?? _attachments.take(2).toList(),
              imagePaths: ImagePaths(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return progressNotifier;
}

class _RecordingSaveSession extends DriveSaveSession {
  final saves = <List<SaveToDriveTarget>>[];
  final stops = <String>[];

  @override
  Map<String, BlobActivity> build(DriveSaveScopeKey key) => const {};

  @override
  void save(List<SaveToDriveTarget> targets) => saves.add(targets);

  @override
  void stop(String emailKey) => stops.add(emailKey);
}
