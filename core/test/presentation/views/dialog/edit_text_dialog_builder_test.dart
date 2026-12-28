import 'package:core/presentation/views/dialog/edit_text_dialog_builder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const invalidNameError = 'Invalid name';
  const initialError = 'Incorrect password';

  String? validateName(String value) =>
      value.contains('.') ? invalidNameError : null;

  Future<List<String>> pumpDialog(
    WidgetTester tester, {
    bool obscureText = false,
    String? error,
    String title = 'Rename folder',
  }) async {
    final submittedValues = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EditTextDialogBuilder(
            title: title,
            value: 'Inbox',
            positiveText: 'Rename',
            negativeText: 'Cancel',
            obscureText: obscureText,
            initialError: error,
            onPositiveButtonAction: submittedValues.add,
            onInputErrorChanged: validateName,
          ),
        ),
      ),
    );

    return submittedValues;
  }

  void setSurfaceSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  group('EditTextDialogBuilder', () {
    testWidgets('should wrap a long title on a phone instead of cutting it', (tester) async {
      const title = 'Password-protected PDF';
      setSurfaceSize(tester, const Size(402, 681));

      await pumpDialog(tester, title: title);

      final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
      final lineHeight = paragraph.getFullHeightForCaret(const TextPosition(offset: 0));
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.height, greaterThan(lineHeight * 1.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('should not overflow when the keyboard is open', (tester) async {
      setSurfaceSize(tester, const Size(320, 568));
      tester.view.viewInsets = const FakeViewPadding(bottom: 253);

      await pumpDialog(tester, title: 'Password-protected PDF', error: initialError);

      expect(tester.takeException(), isNull);
    });

    testWidgets('should keep a short title in a 48 high box', (tester) async {
      setSurfaceSize(tester, const Size(1200, 800));

      await pumpDialog(tester, title: 'Rename');

      final titleBox = find.ancestor(
        of: find.text('Rename').first,
        matching: find.byType(Container),
      ).first;
      // 48 of content plus the 12 top margin.
      expect(tester.getSize(titleBox).height, 60);
    });

    testWidgets(
      'should validate on confirm when it is tapped before the debounced validation runs',
      (tester) async {
        final submittedValues = await pumpDialog(tester);

        await tester.enterText(find.byType(TextField), 'a.b');
        await tester.tap(find.text('Rename'));
        await tester.pump();

        expect(submittedValues, isEmpty);
        expect(find.text(invalidNameError), findsOneWidget);
        expect(tester.widget<Text>(find.text(invalidNameError)).maxLines, 3);

        await tester.pump(const Duration(milliseconds: 500));
      },
    );

    testWidgets('should submit a valid value on confirm', (tester) async {
      final submittedValues = await pumpDialog(tester);

      await tester.enterText(find.byType(TextField), 'a/b');
      await tester.tap(find.text('Rename'));
      await tester.pump();

      expect(submittedValues, ['a/b']);
      expect(find.text(invalidNameError), findsNothing);
    });

    testWidgets('should submit a valid value when Enter is pressed', (tester) async {
      final submittedValues = await pumpDialog(tester);

      await tester.enterText(find.byType(TextField), 'a/b');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submittedValues, ['a/b']);
      expect(find.text(invalidNameError), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('should not submit an invalid value when Enter is pressed', (tester) async {
      final submittedValues = await pumpDialog(tester);

      await tester.enterText(find.byType(TextField), 'a.b');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submittedValues, isEmpty);
      expect(find.text(invalidNameError), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('should not obscure text by default', (tester) async {
      await pumpDialog(tester);

      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
    });

    testWidgets('should obscure text when obscureText is true', (tester) async {
      await pumpDialog(tester, obscureText: true);

      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    });

    testWidgets('should display initial error until the text changes', (tester) async {
      await pumpDialog(tester, error: initialError);
      expect(find.text(initialError), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();

      expect(find.text(initialError), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('should allow submitting while initial error is displayed', (tester) async {
      final submittedValues = await pumpDialog(tester, error: initialError);

      await tester.tap(find.text('Rename'));
      await tester.pump();

      expect(submittedValues, ['Inbox']);
    });
  });
}
