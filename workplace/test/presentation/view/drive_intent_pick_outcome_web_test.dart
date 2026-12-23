@TestOn('chrome')

import 'dart:convert';
import 'dart:js_interop';

import 'package:core/presentation/views/html_viewer/html_iframe_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_html/html.dart' as html;
import 'package:web/web.dart' as web;
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';

const _intentId = 'pick-outcome';
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

const _twoDocuments = {
  'document': [
    {'id': 'one', 'name': 'one.pdf', 'size': 512},
    {'id': 'two', 'name': 'two.pdf', 'size': 512},
  ],
};

Matcher _picked(List<String> ids) => isA<DrivePickOutcomePicked>().having(
      (outcome) => outcome.documents.map((document) => document.id),
      'document ids',
      ids,
    );

void main() {
  final cases = <(String, String, Map<String, Object?>, Matcher)>[
    ('the selected documents in order', 'done', _twoDocuments, _picked(['one', 'two'])),
    ('an empty pick when done has no document', 'done', const {}, _picked([])),
    ('a cancel', 'cancel', const {}, isA<DrivePickOutcomeCancelled>()),
    (
      'the Drive error message and status',
      'error',
      const {'error': {'message': 'Picker unavailable', 'status': 503}},
      isA<DrivePickOutcomeFailed>().having(
        (outcome) => outcome.error,
        'error',
        isA<DriveIntentErrorException>()
            .having((error) => error.message, 'message', 'Picker unavailable')
            .having((error) => error.status, 'status', 503),
      ),
    ),
  ];

  for (final (name, action, extra, outcome) in cases) {
    testWidgets('PICK returns $name', (tester) async {
      final picker = await _openPicker(tester);
      _send(picker.iframe, action, extra);
      await tester.pumpAndSettle();

      expect(find.byType(DriveIntentWebViewModal), findsNothing);
      expect(await picker.outcome, outcome);
    });
  }
}

Future<({html.IFrameElement iframe, Future<DrivePickOutcome?> outcome})> _openPicker(
  WidgetTester tester,
) async {
  await tester.pumpWidget(const MaterialApp(home: Scaffold()));
  final outcome = showDialog<DrivePickOutcome>(
    context: tester.element(find.byType(Scaffold)),
    builder: (_) => DriveIntentWebViewModal(
      intentLoader: () async => WorkplaceIntent(
        intentId: _intentId,
        intentUrl: Uri.dataFromString('', mimeType: 'text/html'),
      ),
      filePickerConfig: const WorkplaceFilePickerConfigRequest(
        sharingLink: WorkplaceActionConfigRequest(),
        downloadLink: null,
        theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
      ),
      imageAssets: const DriveIntentImageAssets(
        driveLogo: _icon,
        closeIcon: _icon,
        searchIcon: _icon,
      ),
    ),
  );
  await tester.pumpAndSettle();

  final iframe = html.IFrameElement();
  html.document.body!.append(iframe);
  addTearDown(iframe.remove);
  tester.widget<HtmlIframeWidget>(find.byType(HtmlIframeWidget)).onIframeCreated!(iframe);
  await tester.pump();
  return (iframe: iframe, outcome: outcome);
}

void _send(html.IFrameElement iframe, String action, Map<String, Object?> extra) {
  final source = ((iframe as JSObject) as web.HTMLIFrameElement).contentWindow!;
  web.window.dispatchEvent(web.MessageEvent('message', web.MessageEventInit(
    data: jsonEncode({'type': 'intent-$_intentId:$action', ...extra}).toJS,
    origin: 'null',
    source: source,
  )));
}
