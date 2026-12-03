import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

void main() {
  Future<void> openDialog(WidgetTester tester, {required bool canPop}) async {
    await tester.pumpWidget(GetMaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => PopScope(
              canPop: canPop,
              child: const Text('dialog'),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a Flutter showDialog route counts as an open popup route',
      (tester) async {
    await openDialog(tester, canPop: true);

    expect(isPopupRouteOpen, isTrue);
  });

  testWidgets('Back keeps a dialog that refuses to pop', (tester) async {
    await openDialog(tester, canPop: false);

    popBackOrLetDialogHandleIt();
    await tester.pumpAndSettle();

    expect(find.text('dialog'), findsOneWidget);
  });

  testWidgets('Back closes a dialog that allows popping', (tester) async {
    await openDialog(tester, canPop: true);

    popBackOrLetDialogHandleIt();
    await tester.pumpAndSettle();

    expect(find.text('dialog'), findsNothing);
    expect(isPopupRouteOpen, isFalse);
  });
}
