import 'dart:convert';

import 'package:core/utils/platform_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/l10n/workplace_localizations.dart';
import 'package:workplace/presentation/mixin/drive_intent_message_handler_mixin.dart';
import 'package:workplace/presentation/mixin/drive_picker_state_mixin.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_origin_validator.dart';
import 'package:workplace/presentation/model/drive_intent_outcome.dart';
import 'package:workplace/presentation/model/drive_picker_session.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';

// Exercise the picker route on the VM, including after its opener is disposed.
const _origin = 'https://drive.example.com';
const _intentId = 'intent-1';

WorkplaceIntent _intent() => WorkplaceIntent(
      intentId: _intentId,
      intentUrl: Uri.parse('$_origin/pick'),
      client: _origin,
    );

Future<WorkplaceIntent> _fetchIntentStub({
  required WorkplaceFilePickerConfigRequest filePickerConfig,
}) async =>
    _intent();

void _driveIframePosts(String type, {Object? document}) {
  DriveIntentMessageRouter.instance.dispatch(
    jsonEncode({'type': 'intent-$_intentId:$type', if (document != null) 'document': document}),
    _origin,
    null,
  );
}

Widget _app(Widget home) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

class _DriveModalUnderTest extends StatefulWidget {
  const _DriveModalUnderTest();

  @override
  State<_DriveModalUnderTest> createState() => _DriveModalUnderTestState();
}

class _DriveModalUnderTestState extends State<_DriveModalUnderTest>
    with DriveIntentMessageHandlerMixin<_DriveModalUnderTest> {
  final List<DriveIntentOutcome> outcomes = [];
  final List<String> ackCalls = [];
  // Observe delivery independently of the phase-closed guard.
  final List<String> forwarded = [];

  // Fast, but clear of the dialog's entry animation so pumpAndSettle can't
  // burn the deadline (production is 20s).
  @override
  Duration get readyTimeout => const Duration(seconds: 5);

  @override
  DriveOriginValidator get originValidator => const WebDriveOriginValidator();

  @override
  bool ownsMessageSource(Object? source) => true;

  @override
  void initState() {
    super.initState();
    startLoading(() async => _intent());
    // Stands in for HtmlIframeWidget.onIframeCreated.
    notifyPlatformViewReady();
  }

  @override
  void onMessage({required String raw, required String? origin}) {
    forwarded.add(raw);
    super.onMessage(raw: raw, origin: origin);
  }

  @override
  Future<void> loadIntent(WorkplaceIntent intent) async {}

  @override
  Future<void> sendAck() async => ackCalls.add('ack');

  @override
  void onFinished(DriveIntentOutcome outcome) => outcomes.add(outcome);

  @override
  Widget build(BuildContext context) => Text(
        showSkeleton ? 'skeleton' : 'drive-picker',
        textDirection: TextDirection.ltr,
      );
}

Future<_DriveModalUnderTestState> _openModalInDialog(WidgetTester tester) async {
  late BuildContext hostContext;
  await tester.pumpWidget(_app(Builder(builder: (ctx) {
    hostContext = ctx;
    return const Scaffold();
  })));

  showDialog<DriveIntentOutcome>(
    context: hostContext,
    barrierDismissible: false,
    builder: (_) => const _DriveModalUnderTest(),
  );
  await tester.pumpAndSettle();

  return tester.state<_DriveModalUnderTestState>(
    find.byType(_DriveModalUnderTest),
  );
}

void _modalRouteTests() {
  testWidgets('while open, router messages drive the handshake', (tester) async {
    final modal = await _openModalInDialog(tester);

    _driveIframePosts('ready');
    _driveIframePosts('readyToUse');
    await tester.pump();

    expect(modal.ackCalls, hasLength(1));
    expect(modal.showSkeleton, isFalse);
    expect(find.text('drive-picker'), findsOneWidget);
  });

  testWidgets('a routed message is delivered once',
      (tester) async {
    final modal = await _openModalInDialog(tester);

    _driveIframePosts('ready');
    await tester.pump();

    expect(modal.ackCalls, hasLength(1));
  });

  testWidgets('the modal removes its route when it closes',
      (tester) async {
    final modal = await _openModalInDialog(tester);
    _driveIframePosts('ready');
    expect(modal.forwarded, hasLength(1), reason: 'sanity: live while open');

    modal.cancel();
    await tester.pumpAndSettle();
    expect(find.byType(_DriveModalUnderTest), findsNothing);

    expect(DriveIntentMessageRouter.instance.routeCount, 0);
    final beforeCount = modal.forwarded.length;
    _driveIframePosts('readyToUse');

    expect(
      modal.forwarded,
      hasLength(beforeCount),
      reason: 'a closed modal must stop receiving routed messages',
    );
  });

  testWidgets('disposing an open modal removes its route', (tester) async {
    final modal = await _openModalInDialog(tester);
    _driveIframePosts('ready');
    expect(modal.forwarded, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    expect(DriveIntentMessageRouter.instance.routeCount, 0);
    _driveIframePosts('readyToUse');
    expect(modal.forwarded, hasLength(1));

    final nextModal = await _openModalInDialog(tester);
    _driveIframePosts('ready');
    expect(modal.forwarded, hasLength(1));
    expect(nextModal.forwarded, hasLength(1));
  });

  testWidgets('no handshake → the modal times out (timeout wiring intact)',
      (tester) async {
    final modal = await _openModalInDialog(tester);

    await tester.pump(const Duration(seconds: 6));

    expect(modal.outcomes, hasLength(1));
    expect(modal.outcomes.single, isA<DriveIntentOutcomeFailed>());
  });
}

// The context-menu tile pops its own route before opening the picker.
class _MenuTileUnderTest extends StatefulWidget {
  const _MenuTileUnderTest();

  @override
  State<_MenuTileUnderTest> createState() => _MenuTileUnderTestState();
}

class _MenuTileUnderTestState extends State<_MenuTileUnderTest>
    with DrivePickerStateMixin<_MenuTileUnderTest> {
  @override
  DrivePickerSession get session => DrivePickerSession(
        uploadFromUrlSupported: () => false,
        maxAttachmentSizeBytesGetter: () => null,
        remainingAttachmentCapacityBytesGetter: () => null,
        onFetchIntent: _fetchIntentStub,
      );

  @override
  DriveIntentImageAssets get driveIntentImageAssets =>
      const DriveIntentImageAssets(driveLogo: '', closeIcon: '', searchIcon: '');

  @override
  Future<DriveIntentOutcome?> openDrivePickerModal(
    WorkplaceFilePickerConfigRequest filePickerConfig,
  ) {
    return showDialog<DriveIntentOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DriveModalUnderTest(),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
        title: const Text('Attach from Drive'),
        onTap: () {
          Navigator.pop(context);
          onPickerTap();
        },
      );
}

Future<_DriveModalUnderTestState> _openPickerFromContextMenu(
  WidgetTester tester,
) async {
  late BuildContext hostContext;
  await tester.pumpWidget(_app(Builder(builder: (ctx) {
    hostContext = ctx;
    return const Scaffold();
  })));

  showModalBottomSheet<void>(
    context: hostContext,
    builder: (_) => const _MenuTileUnderTest(),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Attach from Drive'));
  await tester.pumpAndSettle();

  return tester.state<_DriveModalUnderTestState>(
    find.byType(_DriveModalUnderTest),
  );
}

void _contextMenuEndToEndTests() {
  testWidgets(
    'after the tile pops its route, the Drive handshake still reaches the '
    'modal — skeleton hides, no timeout',
    (tester) async {
      final modal = await _openPickerFromContextMenu(tester);
      expect(find.byType(_MenuTileUnderTest), findsNothing,
          reason: 'the tile route was popped before the modal opened');

      _driveIframePosts('ready');
      _driveIframePosts('readyToUse');
      await tester.pump();

      expect(modal.ackCalls, hasLength(1));
      expect(modal.showSkeleton, isFalse);

      await tester.pump(const Duration(seconds: 6));
      expect(modal.outcomes, isEmpty);
    },
  );

  testWidgets('a "done" pick from the context-menu flow resolves as Done',
      (tester) async {
    final modal = await _openPickerFromContextMenu(tester);

    _driveIframePosts('ready');
    await tester.pump();
    expect(modal.ackCalls, hasLength(1));

    const document = [
      {'id': 'doc1', 'name': 'file.pdf', 'size': 512, 'mimeType': 'application/pdf'},
    ];
    _driveIframePosts('done', document: document);
    await tester.pumpAndSettle();

    expect(modal.outcomes, hasLength(1));
    expect(modal.outcomes.single, const DriveIntentOutcomeDone(document));
  });
}

void main() {
  setUp(() => PlatformInfo.isTestingForWeb = true);
  tearDown(() => PlatformInfo.isTestingForWeb = false);

  group('Drive picker web message-listener lifecycle', () {
    group('modal route', _modalRouteTests);
    group('context-menu end to end', _contextMenuEndToEndTests);
  });
}
