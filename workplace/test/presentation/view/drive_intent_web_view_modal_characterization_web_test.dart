@TestOn('chrome')

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/presentation/views/html_viewer/html_iframe_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_html/html.dart' as html;
import 'package:web/web.dart' as web;
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/drive_move_outcome.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/presentation/intent_client/drive_move_launcher.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

const _intentId = 'browser-pick';
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

@JS('Object.defineProperty')
external void _defineProperty(JSObject object, JSString name, JSObject descriptor);

void main() {
  _moveResultTests();
  _moveDismissalTests();
  _pickerListenerTests();
}

void _moveResultTests() {
  testWidgets('MOVE parses a single Cozy document from the iframe', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final modal = launchDriveMove(
      tester.element(find.byType(Scaffold)),
      intentLoader: () async => WorkplaceIntent(
        intentId: _intentId,
        intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
      ),
      config: const WorkplaceMoveIntentConfig(fileIds: ['one']),
    );
    await tester.pumpAndSettle();
    final iframe = await _attachMoveIframe(tester);

    _sendMove(iframe, 'done', extra: const {
      'document': {
        'id': 'one',
        '_id': 'one',
        '_type': 'io.cozy.files',
        'attributes': {'name': 'report.pdf', 'dir_id': 'folder', 'size': 10},
      },
    });
    await tester.pumpAndSettle();

    expect(find.byType(DriveIntentWebViewModal), findsNothing);
    expect(
      await modal,
      isA<DriveMoveDone>().having((done) => done.files, 'files', const [
        DriveStoredFile(fileId: 'one', name: 'report.pdf', dirId: 'folder', size: 10),
      ]),
    );
  });
}

void _moveDismissalTests() {
  testWidgets('MOVE hides Close, Back, and the backdrop until showCross', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: const Scaffold(),
    ));
    final modal = navigator.currentState!.push<DriveMoveOutcome>(
      MaterialPageRoute(
        builder: (_) => DriveIntentWebViewModal.move(
          intentLoader: () async => WorkplaceIntent(
            intentId: _intentId,
            intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
          ),
          intentData: const {'fileIds': ['one']},
          parseMoveResult: (_) => const DriveMoveDone([]),
          imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final iframe = await _attachMoveIframe(tester);

    final close = find.byType(TMailButtonWidget);
    final shell = find.byType(DriveIntentWebViewModalShell);
    _sendMove(iframe, 'readyToUse');
    await tester.pump();
    expect(close, findsNothing);

    _sendMove(iframe, 'hideCross');
    await tester.pump();
    expect(close, findsNothing);
    tester.widget<DriveIntentWebViewModalShell>(shell).onBarrierTap!();
    await navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(shell, findsOneWidget);

    _sendMove(iframe, 'showCross');
    await tester.pump();
    expect(close, findsNothing);
    expect(ModalRoute.of(tester.element(shell))?.popDisposition, RoutePopDisposition.pop);
    tester.widget<DriveIntentWebViewModalShell>(shell).onBarrierTap!();
    await tester.pumpAndSettle();
    expect(await modal, isA<DriveMoveCancelled>());
  });

  testWidgets('MOVE skeleton drops its Close while Drive hides the cross', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: const Scaffold(),
    ));
    unawaited(navigator.currentState!.push<DriveMoveOutcome>(
      MaterialPageRoute(
        builder: (_) => DriveIntentWebViewModal.move(
          intentLoader: () async => WorkplaceIntent(
            intentId: _intentId,
            intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
          ),
          intentData: const {'fileIds': ['one']},
          parseMoveResult: (_) => const DriveMoveDone([]),
          imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final iframe = html.IFrameElement();
    html.document.body!.append(iframe);
    addTearDown(iframe.remove);
    tester.widget<HtmlIframeWidget>(find.byType(HtmlIframeWidget)).onIframeCreated!(iframe);
    await tester.pump();

    void send(String action) {
      final source = ((iframe as JSObject) as web.HTMLIFrameElement).contentWindow!;
      web.window.dispatchEvent(web.MessageEvent('message', web.MessageEventInit(
        data: jsonEncode({'type': 'intent-$_intentId:$action'}).toJS,
        origin: 'null',
        source: source,
      )));
    }

    final buttons = find.byType(TMailButtonWidget);
    final withClose = tester.widgetList(buttons).length;

    send('hideCross');
    await tester.pump();
    expect(buttons, findsNWidgets(withClose - 1));

    send('showCross');
    await tester.pump();
    expect(buttons, findsNWidgets(withClose));

    send('cancel');
    await tester.pumpAndSettle();
  });
}

Future<html.IFrameElement> _attachMoveIframe(WidgetTester tester) async {
  final iframe = html.IFrameElement();
  html.document.body!.append(iframe);
  addTearDown(iframe.remove);
  tester.widget<HtmlIframeWidget>(find.byType(HtmlIframeWidget)).onIframeCreated!(iframe);
  await tester.pump();
  return iframe;
}

void _sendMove(html.IFrameElement iframe, String action, {Map<String, Object?>? extra}) {
  final source = ((iframe as JSObject) as web.HTMLIFrameElement).contentWindow!;
  web.window.dispatchEvent(web.MessageEvent('message', web.MessageEventInit(
    data: jsonEncode({'type': 'intent-$_intentId:$action', ...?extra}).toJS,
    origin: 'null',
    source: source,
  )));
}

void _pickerListenerTests() {
  testWidgets('the picker listens at its first ready and detaches when popped externally', (tester) async {
    final picker = _BrowserPicker();
    await picker.open(tester);
    expect(find.byType(HtmlElementView), findsOneWidget);

    final ready = _MessageProbe('ready');
    picker.intent.complete(WorkplaceIntent(
      intentId: _intentId,
      intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
    ));
    await tester.pumpAndSettle();
    ready.dispatch();
    await tester.pumpAndSettle();
    expect(ready.reads, 1);

    picker.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await picker.result, isNull);
    expect(find.byType(DriveIntentWebViewModal), findsNothing);

    ready.dispatch();
    expect(ready.reads, 1, reason: 'a disposed picker must stop reading browser messages');
  });
}

class _BrowserPicker {
  final navigator = GlobalKey<NavigatorState>();
  final intent = Completer<WorkplaceIntent>();
  late final Future<DrivePickOutcome?> result;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: const Scaffold(),
    ));
    result = navigator.currentState!.push<DrivePickOutcome>(
      MaterialPageRoute(
        builder: (_) => DriveIntentWebViewModal(
          intentLoader: () => intent.future,
          filePickerConfig: const WorkplaceFilePickerConfigRequest(
            sharingLink: WorkplaceActionConfigRequest(),
            downloadLink: null,
            theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
          ),
          imageAssets: const DriveIntentImageAssets(driveLogo: _icon, closeIcon: _icon, searchIcon: _icon),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

class _MessageProbe {
  _MessageProbe(this.action);

  final String action;
  int reads = 0;

  void dispatch() {
    final event = web.MessageEvent('message', web.MessageEventInit(origin: 'null'));
    final descriptor = JSObject()
      ..setProperty('get'.toJS, _readPayload.toJS);
    // Observe transport delivery even after the handler's own close guard.
    _defineProperty(event, 'data'.toJS, descriptor);
    web.window.dispatchEvent(event);
  }

  JSString _readPayload() {
    reads++;
    return jsonEncode({'type': 'intent-$_intentId:$action'}).toJS;
  }
}

