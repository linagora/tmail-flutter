@TestOn('chrome')

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_intent_outcome.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';

const _intentId = 'browser-pick';
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

@JS('Object.defineProperty')
external void _defineProperty(JSObject object, JSString name, JSObject descriptor);

void main() {
  testWidgets('popping the picker externally leaves no route and no window listener', (tester) async {
    final picker = _BrowserPicker();
    await picker.open(tester);
    expect(find.byType(HtmlElementView), findsOneWidget);

    picker.intent.complete(WorkplaceIntent(
      intentId: _intentId,
      intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
    ));
    await tester.pumpAndSettle();

    picker.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await picker.result, isNull);
    expect(find.byType(DriveIntentWebViewModal), findsNothing);
    expect(DriveIntentMessageRouter.instance.routeCount, 0);

    final ready = _MessageProbe('ready');
    ready.dispatch();
    expect(ready.reads, 0, reason: 'a disposed picker must stop reading browser messages');
  });
}

class _BrowserPicker {
  final navigator = GlobalKey<NavigatorState>();
  final intent = Completer<WorkplaceIntent>();
  late final Future<DriveIntentOutcome?> result;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: const Scaffold(),
    ));
    result = navigator.currentState!.push<DriveIntentOutcome>(
      MaterialPageRoute(
        builder: (_) => DriveIntentWebViewModal(
          intentLoader: () => intent.future,
          intentData: (const WorkplaceFilePickerConfigRequest(
            sharingLink: WorkplaceActionConfigRequest(),
            downloadLink: null,
            theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
          )).toJson(),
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

