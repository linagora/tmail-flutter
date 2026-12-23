@TestOn('vm')

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_pick_outcome.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

import 'drive_intent_mobile_fakes.dart';

const _intentId = 'pick-outcome';
const _icon = 'packages/linagora_design_flutter/assets/images/calendar_today.svg';

void main() {
  for (final ids in [const ['one'], const ['one', 'two']]) {
    testWidgets('PICK returns ${ids.length} selected documents in order', (tester) async {
      final picker = await _openPicker(tester);
      _send(picker.view, {
        'type': 'intent-$_intentId:done',
        'document': [
          for (final id in ids) {'id': id, 'name': '$id.pdf', 'size': 512},
        ],
      });
      await tester.pumpAndSettle();

      final result = await picker.outcome as DrivePickOutcomePicked;
      expect(result.documents.map((document) => document.id), ids);
    });
  }

  testWidgets('closing PICK returns a cancelled outcome', (tester) async {
    final picker = await _openPicker(tester);
    tester.widget<DriveIntentWebViewModalShell>(
      find.byType(DriveIntentWebViewModalShell),
    ).onClose();

    await tester.pumpAndSettle();
    expect(await picker.outcome, isA<DrivePickOutcomeCancelled>());
  });

  testWidgets('PICK failure reports the Drive error message and status', (tester) async {
    final picker = await _openPicker(tester);
    _send(picker.view, {
      'type': 'intent-$_intentId:error',
      'error': {'message': 'Picker unavailable', 'status': '503'},
    });
    await tester.pumpAndSettle();

    final result = await picker.outcome as DrivePickOutcomeFailed;
    expect(
      result.error,
      isA<DriveIntentErrorException>()
          .having((error) => error.message, 'message', 'Picker unavailable')
          .having((error) => error.status, 'status', 503),
    );
  });
}

Future<({MobileDriveWebView view, Future<DrivePickOutcome?> outcome})> _openPicker(
  WidgetTester tester,
) async {
  installMobileDriveWebViewPlatform();
  await tester.pumpWidget(const MaterialApp(home: Scaffold()));
  final outcome = showDialog<DrivePickOutcome>(
    context: tester.element(find.byType(Scaffold)),
    builder: (_) => DriveIntentWebViewModal(
      intentLoader: () async => WorkplaceIntent(
        intentId: _intentId,
        intentUrl: mobileDrivePickerUrl,
        client: mobileDrivePickerUrl.origin,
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
  await tester.pump();
  final view = MobileDriveWebView()..attach(tester);
  await tester.pumpAndSettle();
  return (view: view, outcome: outcome);
}

void _send(MobileDriveWebView view, Map<String, Object?> message) {
  view.controller.handler([jsonEncode(message), mobileDrivePickerUrl.origin]);
}
