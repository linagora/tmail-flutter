import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/material.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_subject_widget.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_widget.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  group('EmailSubjectWidget', () {
    final imagePaths = ImagePaths();

    Widget makeTestableWidget({
      required String emailSubject,
      bool isMobileResponsive = false,
    }) {
      return WidgetFixtures.makeTestableWidget(
        child: EmailSubjectWidget(
          emailSubject: emailSubject,
          imagePaths: imagePaths,
          isMobileResponsive: isMobileResponsive,
        ),
      );
    }

    testWidgets(
      'should render nothing when subject is empty',
      (tester) async {
        await tester.pumpWidget(makeTestableWidget(emailSubject: ''));
        await tester.pumpAndSettle();

        expect(find.byType(SelectableText), findsNothing);
        expect(find.byType(Text), findsNothing);
      },
    );

    _testLabelChips(imagePaths);

    group('when platform is mobile', () {
      testWidgets(
        'should render SelectableText when isMobileResponsive is false',
        (tester) async {
          const subject = 'Meeting tomorrow';

          await tester.pumpWidget(makeTestableWidget(emailSubject: subject));
          await tester.pumpAndSettle();

          expect(find.byType(SelectableText), findsOneWidget);
          expect(find.text(subject), findsOneWidget);
        },
      );

      testWidgets(
        'should render SelectableText when isMobileResponsive is true',
        (tester) async {
          const subject = 'Important: Action required';

          await tester.pumpWidget(
            makeTestableWidget(emailSubject: subject, isMobileResponsive: true),
          );
          await tester.pumpAndSettle();

          expect(find.byType(SelectableText), findsOneWidget);
          expect(find.text(subject), findsOneWidget);
        },
      );
    });

    group('when platform is web', () {
      setUp(() => PlatformInfo.isTestingForWeb = true);
      tearDown(() => PlatformInfo.isTestingForWeb = false);

      testWidgets(
        'should render Text when subject is not empty',
        (tester) async {
          const subject = 'Meeting tomorrow';

          await tester.pumpWidget(makeTestableWidget(emailSubject: subject));
          await tester.pumpAndSettle();

          expect(find.byType(SelectableText), findsNothing);
          expect(find.text(subject), findsOneWidget);
        },
      );
    });
  });
}

void _testLabelChips(ImagePaths imagePaths) {
  group('with label chips', () {
    final workLabel = Label(
      id: Id('work'),
      keyword: KeyWordIdentifier('\$label_work'),
      displayName: 'Work',
    );

    Finder removeButtonOf(String labelName) => find.descendant(
          of: find.widgetWithText(LabelWidget, labelName),
          matching: find.byType(TMailButtonWidget),
        );

    for (final keyword in ['dr', 'DR']) {
      testWidgets(
        'should offer no remove button on the $keyword label chip',
        (tester) async {
          final removedLabels = <Label>[];
          await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
            child: EmailSubjectWidget(
              emailSubject: 'Subject',
              imagePaths: imagePaths,
              isMobileResponsive: false,
              labels: [
                workLabel,
                Label(
                  id: Id('restricted'),
                  keyword: KeyWordIdentifier(keyword),
                  displayName: 'Restricted',
                ),
              ],
              onDeleteLabelAction: removedLabels.add,
            ),
          ));
          await tester.pumpAndSettle();

          expect(find.widgetWithText(LabelWidget, 'Restricted'), findsOneWidget);
          expect(removeButtonOf('Restricted'), findsNothing);
          expect(removeButtonOf('Work'), findsOneWidget);

          await tester.tap(removeButtonOf('Work'));
          await tester.pumpAndSettle();

          expect(removedLabels, [workLabel]);
        },
      );
    }
  });
}
