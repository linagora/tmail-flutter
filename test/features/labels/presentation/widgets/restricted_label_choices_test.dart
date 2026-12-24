import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/add_label_to_email_modal.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/choose_label_modal.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_item_context_menu.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_list_context_menu.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/no_label_yet_widget.dart';

import '../../../../fixtures/widget_fixtures.dart';

final _imagePaths = ImagePaths();
final _workLabel = Label(
  id: Id('work'),
  keyword: KeyWordIdentifier('\$label_work'),
  displayName: 'Work',
);

Label _restrictedLabel(String keyword) => Label(
      id: Id('restricted'),
      keyword: KeyWordIdentifier(keyword),
      displayName: 'Restricted',
    );

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(WidgetFixtures.makeTestableWidget(child: child));
  await tester.pumpAndSettle();
}

void main() {
  _testLabelListContextMenu();
  _testChooseLabelModal();
  _testAddLabelToEmailModal();
}

void _testLabelListContextMenu() {
  group('LabelListContextMenu', () {
    Widget menu(List<Label> labels) => LabelListContextMenu(
          labelList: labels,
          emailLabels: labels,
          imagePaths: _imagePaths,
          onSelectLabelAction: (_, __) {},
          onCreateANewLabelAction: () {},
        );

    for (final keyword in ['dr', 'DR']) {
      testWidgets(
        'should offer only the other labels when the $keyword label exists',
        (tester) async {
          await _pump(tester, menu([_workLabel, _restrictedLabel(keyword)]));

          expect(find.byType(LabelItemContextMenu), findsOneWidget);
          expect(find.text('Work'), findsOneWidget);
          expect(find.text('Restricted'), findsNothing);
        },
      );
    }

    testWidgets(
      'should show only the create button when the restricted label is the only one',
      (tester) async {
        await _pump(tester, menu([_restrictedLabel('dr')]));

        expect(find.byType(LabelItemContextMenu), findsNothing);
        expect(find.byType(Divider), findsNothing);
      },
    );
  });
}

void _testChooseLabelModal() {
  group('ChooseLabelModal', () {
    Widget modal(List<Label> labels) => ChooseLabelModal(
          labels: labels,
          imagePaths: _imagePaths,
          onLabelAsToEmailsAction: (_) {},
          onCreateALabelAction: () async => null,
        );

    testWidgets(
      'should not offer the restricted label',
      (tester) async {
        await _pump(tester, modal([_workLabel, _restrictedLabel('DR')]));

        expect(find.text('Work'), findsOneWidget);
        expect(find.text('Restricted'), findsNothing);
        expect(find.byType(NoLabelYetWidget), findsNothing);
      },
    );

    testWidgets(
      'should show the empty state when the restricted label is the only one',
      (tester) async {
        await _pump(tester, modal([_restrictedLabel('dr')]));

        expect(find.byType(NoLabelYetWidget), findsOneWidget);
        expect(find.text('Restricted'), findsNothing);
      },
    );
  });
}

void _testAddLabelToEmailModal() {
  testWidgets('AddLabelToEmailModal should not offer the restricted label', (tester) async {
    Get.put<ImagePaths>(_imagePaths);
    addTearDown(Get.reset);

    await _pump(tester, AddLabelToEmailModal(
      labels: [_workLabel, _restrictedLabel('dr')],
      emailLabels: const [],
      emailIds: const [],
      onAddLabelToEmailsCallback: (_, __, ___) {},
      onCreateANewLabelAction: () {},
    ));

    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Restricted'), findsNothing);
  });
}
