@TestOn('vm')

import 'dart:async';

import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_level.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/drive_intent_client.dart';
import 'package:workplace/presentation/intent_client/drive_intent_creator.dart';
import 'package:workplace/presentation/intent_client/drive_intent_protocol.dart';
import 'package:workplace/presentation/intent_client/live_drive_web_views.dart';
import 'package:workplace/presentation/mixin/drive_intent_shims.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

import '../intent_client/intent_client_fakes.dart';
import 'drive_intent_mobile_fakes.dart';

void main() {
  _outcomeTests();
  _documentShapeTests();
  _dismissalTests();
  _closeTests();
  _hungPageTests();
  _pageTests();
  _unreadableResultTests();
}

class _ErrorLevelRecorder extends LogHandler {
  final records = <LogRecord>[];

  @override
  bool acceptsLevel(Level level) => level == Level.error || level == Level.critical;

  @override
  void handle(LogRecord record) => records.add(record);
}

_ErrorLevelRecorder _recordErrors() {
  final recorder = _ErrorLevelRecorder();
  AppLoggerRegistry.instance.registerHandler(recorder);
  addTearDown(AppLoggerRegistry.instance.resetForTesting);
  return recorder;
}

// Drive may already have moved the files when its answer cannot be read: that must leave a trace.
void _unreadableResultTests() {
  for (final (name, document) in [
    ('not a document', false),
    ('an entry without an id', [{'name': 'no id'}]),
  ]) {
    testWidgets('MOVE logs a done result it cannot read: $name', (tester) async {
      final recorder = _recordErrors();
      final move = await _openMove(tester);
      await move.sendMove(message('done', extra: {'document': document}));
      await tester.pumpAndSettle();

      expect(await move.moveResult, _invalidMove);
      expect(recorder.records, isNotEmpty);
    });
  }

  testWidgets('MOVE logs no error for a done result it can read', (tester) async {
    final recorder = _recordErrors();
    final move = await _openMove(tester);
    await move.sendMove(message('done', extra: {'document': [{'_id': 'f1', 'dir_id': 'folder'}]}));
    await tester.pumpAndSettle();

    expect(await move.moveResult, isA<DriveMoveDone>());
    expect(recorder.records, isEmpty);
  });
}

void _outcomeTests() {
  final cases = [
    ('done', {'document': [{'_id': 'f1', 'dir_id': 'folder'}]},
      isA<DriveMoveDone>().having((done) => done.files.single.fileId, 'file id', 'f1')),
    ('cancel', null, isA<DriveMoveCancelled>()),
    ('error', {'error': {'message': 'failed', 'status': 403}},
      isA<DriveMoveFailed>().having(
        (failed) => failed.error,
        'intent error',
        isA<DriveIntentErrorException>().having((error) => error.status, 'status', 403),
      )),
    ('done', null, _invalidMove),
    ('done', {'document': false}, _invalidMove),
    ('done', {'document': [{'name': 'no id'}]}, _invalidMove),
  ];

  for (final (index, (action, extra, outcome)) in cases.indexed) {
    testWidgets('MOVE delivers the outcome for $action ($index)', (tester) async {
      final move = await _openMove(tester);
      await move.sendMove(message(action, extra: extra));
      await tester.pumpAndSettle();
      expect(await move.moveResult, outcome);
    });
  }

  testWidgets('MOVE returns a creation error', (tester) async {
    final error = StateError('creation failed');
    final move = await _openMove(tester, creationError: error);
    expect(await move.moveResult, isA<DriveMoveFailed>().having((failed) => failed.error, 'error', error));
  });

  testWidgets('MOVE returns a page load failure', (tester) async {
    final move = await _openMove(tester);
    move.httpFailure(isMainFrame: true);
    await tester.pumpAndSettle();
    expect(await move.moveResult, _pageLoadFailure);
  });
}

void _documentShapeTests() {
  testWidgets('MOVE accepts a single Cozy document', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('done', extra: {
      'document': {
        'id': 'f1',
        '_id': 'f1',
        '_type': 'io.cozy.files',
        'attributes': {'name': 'report.pdf', 'dir_id': 'folder', 'size': 10},
      },
    }));
    await tester.pumpAndSettle();

    expect(find.byType(DriveIntentWebViewModal), findsNothing);
    expect(
      await move.moveResult,
      isA<DriveMoveDone>().having((done) => done.files, 'files', const [
        DriveStoredFile(fileId: 'f1', name: 'report.pdf', dirId: 'folder', size: 10),
      ]),
    );
  });

  for (final (name, document) in [
    ('flat', {'_id': 'f1', 'name': 'invoice.pdf', 'dir_id': 'dir', 'path': '/Projects/invoice.pdf'}),
    ('with attributes', {
      '_id': 'f1',
      'attributes': {'name': 'invoice.pdf', 'dir_id': 'dir'},
      'path': '/Projects/invoice.pdf',
    }),
  ]) {
    testWidgets('MOVE keeps the path Drive sends on a $name document', (tester) async {
      final move = await _openMove(tester);
      await move.sendMove(message('done', extra: {'document': [document]}));
      await tester.pumpAndSettle();
      expect(
        await move.moveResult,
        isA<DriveMoveDone>().having((done) => done.files.single.path, 'path', '/Projects/invoice.pdf'),
      );
    });
  }
}

void _dismissalTests() {
  testWidgets('MOVE shows no Flutter Close and restores Back after showCross', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('ready'));
    await tester.pump();
    expect(move.controller.scripts.single, contains('"fileIds":["f1"]'));
    await move.sendMove(message('readyToUse'));
    await tester.pump(const Duration(minutes: 2));
    final close = find.byType(TMailButtonWidget);
    expect(close, findsNothing);

    await move.sendMove(message('hideCross'));
    await tester.pump();
    expect(close, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);

    await move.sendMove(message('showCross'));
    await tester.pump();
    expect(close, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });

  testWidgets('MOVE ignores the backdrop until showCross restores it', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('readyToUse'));
    await move.sendMove(message('hideCross'));
    await tester.pump();
    final shell = find.byType(DriveIntentWebViewModalShell);

    tester.widget<DriveIntentWebViewModalShell>(shell).onBarrierTap!();
    await tester.pumpAndSettle();
    expect(shell, findsOneWidget);

    await move.sendMove(message('showCross'));
    await tester.pump();
    tester.widget<DriveIntentWebViewModalShell>(shell).onBarrierTap!();
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });

  testWidgets('MOVE skeleton drops its Close while Drive hides the cross', (tester) async {
    final move = await _openMove(tester);
    final buttons = find.byType(TMailButtonWidget);
    final withClose = tester.widgetList(buttons).length;

    await move.sendMove(message('hideCross'));
    await tester.pump();
    expect(buttons, findsNWidgets(withClose - 1));

    await move.sendMove(message('showCross'));
    await tester.pump();
    expect(buttons, findsNWidgets(withClose));

    await move.sendMove(message('cancel'));
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });
}

void _hungPageTests() {
  testWidgets('MOVE on an iPhone keeps a way out when the Drive page stops answering after ready', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    final move = await _openMove(tester);
    await move.sendMove(message('readyToUse'));
    await tester.pump(const Duration(minutes: 5));

    var ended = false;
    unawaited(move.moveResult.then((_) => ended = true));
    await tester.tapAt(const Offset(196, 20)); // the status bar strip, outside the dialog
    await tester.pump(const Duration(seconds: 1));

    expect(ended, isFalse, reason: 'iOS has no Back; the strip is the only area outside the dialog');
    expect(find.byType(TMailButtonWidget), findsOneWidget, reason: 'a hung page leaves no other exit');
  });
}

void _closeTests() {
  testWidgets('MOVE closes with the other live Drive views before the logout wipe', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('readyToUse'));
    await move.sendMove(message('hideCross'));

    var closed = false;
    final closing = LiveDriveWebViews.closeAll().then((_) => closed = true);
    await tester.pump();
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);
    expect(closed, isFalse);

    await tester.pumpAndSettle();
    await closing;
    expect(find.byType(DriveIntentWebViewModal), findsNothing);
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });
}

void _pageTests() {
  testWidgets('MOVE closes on renderer loss with the cross hidden', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('readyToUse'));
    await move.sendMove(message('hideCross'));
    move.params.onWebContentProcessDidTerminate!(move.webViewController);
    await tester.pumpAndSettle();
    expect(await move.moveResult, _pageLoadFailure);
  });

  testWidgets('MOVE fails when the main frame leaves the intent origin', (tester) async {
    final move = await _openMove(tester);
    await move.sendMove(message('readyToUse'));
    expect(await move.navigate(Uri.parse('https://other.example/')), NavigationActionPolicy.CANCEL);
    await tester.pumpAndSettle();
    expect(await move.moveResult, _pageLoadFailure);
  });

  testWidgets('MOVE allows same-origin and subframe navigation', (tester) async {
    final move = await _openMove(tester);
    expect(await move.navigate(Uri.parse('$driveOrigin/next')), NavigationActionPolicy.ALLOW);
    expect(
      await move.navigate(Uri.parse('https://other.example/'), isMainFrame: false),
      NavigationActionPolicy.ALLOW,
    );
    await move.sendMove(message('cancel'));
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });

  testWidgets('MOVE closes its own route when covered by another dialog', (tester) async {
    final move = await _openMove(tester);
    final context = tester.element(find.text('Open MOVE'));
    final upper = showDialog<void>(context: context, builder: (_) => const Text('Upper'));
    await tester.pumpAndSettle();

    await move.sendMove(message('cancel'));
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
    expect(find.text('Upper'), findsOneWidget);
    Navigator.of(context).pop();
    await upper;
  });

  testWidgets('MOVE ignores Drive messages while the page is off the intent origin', (tester) async {
    final move = await _openMove(tester);
    final intentPage = move.controller.loadedUrl;
    move.controller.loadedUrl = Uri.parse('https://other.example/');
    await move.sendMove(message('cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(DriveIntentWebViewModal), findsOneWidget);

    move.controller.loadedUrl = intentPage;
    await move.sendMove(message('cancel'));
    await tester.pumpAndSettle();
    expect(await move.moveResult, isA<DriveMoveCancelled>());
  });

  for (final (platform, injected) in [(TargetPlatform.iOS, true), (TargetPlatform.android, false)]) {
    testWidgets('MOVE injects the focus-zoom shim only on iOS ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final move = await _openMove(tester);
        final params = lastDriveWebViewParams!;
        final sources = params.initialUserScripts!.map((script) => script.source);
        expect(sources.contains(DriveIntentShims.noInputZoomShim), injected);
        expect(params.initialSettings!.ignoresViewportScaleLimits, isTrue);
        await move.sendMove(message('cancel'));
        await tester.pumpAndSettle();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}

final _invalidMove =
    isA<DriveMoveDoneUnreadable>().having((done) => done.error, 'error', isA<FormatException>());
final _pageLoadFailure = _failure(isA<DriveIntentPageLoadException>());

Matcher _failure(Matcher error) =>
    isA<DriveMoveFailed>().having((failed) => failed.error, 'error', error);

Future<_Move> _openMove(WidgetTester tester, {Object? creationError}) async {
  installMobileDriveWebViewPlatform();
  final repository = FakeRepository();
  if (creationError != null) repository.createErrors.add(creationError);
  final client = DriveIntentClient(
    creator: DriveIntentCreator(repository),
    protocol: DriveIntentProtocol(),
    hostFactory: () => throw StateError('MOVE must use the visible modal'),
  );
  const config = WorkplaceMoveIntentConfig(fileIds: ['f1']);
  final move = _Move();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: Builder(builder: (context) => TextButton(
      onPressed: () => move.moveResult = client.move(context, fakeSession(), Uri.parse(driveOrigin), config),
      child: const Text('Open MOVE'),
    ))),
  ));
  await tester.tap(find.text('Open MOVE'));
  await tester.pumpAndSettle();
  expect(repository.configs.single, config);
  if (creationError != null) return move;
  move.attach(tester);
  await tester.pumpAndSettle();
  return move;
}

class _Move extends MobileDriveWebView {
  late Future<DriveMoveOutcome> moveResult;

  Future<void> sendMove(String raw) => controller.sendMainFrameMessage(raw, driveOrigin);
}
