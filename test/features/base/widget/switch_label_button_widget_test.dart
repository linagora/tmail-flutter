import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/widget/switch_label_button_widget.dart';

void main() {
  const longLabel = 'Let this person send every email as me from now on';

  Future<void> pumpLabelFirst(WidgetTester tester, String label) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                // Loose like the row that hosts it, so the widget can be narrower than the width.
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SwitchLabelButtonWidget(
                    imagePaths: ImagePaths(),
                    isActive: true,
                    label: label,
                    onSwitchAction: () {},
                    isLabelFirst: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  group('label first', () {
    testWidgets(
      'should wrap a long label within the width it is given, the switch kept beside it',
      (tester) async {
        await pumpLabelFirst(tester, longLabel);

        expect(tester.takeException(), isNull);
        final label = tester.getRect(find.text(longLabel));
        final toggle = tester.getRect(find.byType(InkWell));
        expect(label.height, greaterThan(toggle.height));
        expect(
          toggle.right,
          lessThanOrEqualTo(
            tester.getRect(find.byType(SwitchLabelButtonWidget)).right,
          ),
        );
      },
    );

    testWidgets(
      'should keep a short label on one line, only as wide as it needs',
      (tester) async {
        await pumpLabelFirst(tester, 'On');

        final row = tester.getRect(
          find.descendant(
            of: find.byType(SwitchLabelButtonWidget),
            matching: find.byType(Row),
          ),
        );
        expect(row.width, lessThan(160));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
