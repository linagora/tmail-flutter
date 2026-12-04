import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/user_information_widget.dart';

void main() {
  const address = 'sam@example.com';

  Future<void> pumpInfo(WidgetTester tester, {String? name}) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(body: UserInformationWidget(ownEmailAddress: address, ownDisplayName: name)),
    ));
  }

  double? fontSizeOfAddress(WidgetTester tester) =>
      tester.widget<SelectableText>(find.widgetWithText(SelectableText, address)).style?.fontSize;

  testWidgets('shows the name as title above a smaller address', (tester) async {
    await pumpInfo(tester, name: ' Sam Taylor ');

    expect(tester.widget<Text>(find.text('Sam Taylor')).style?.fontSize, 22);
    expect(fontSizeOfAddress(tester), lessThan(22));
    expect(find.text('ST'), findsOneWidget);
  });

  testWidgets('shows the address alone as title without a name', (tester) async {
    await pumpInfo(tester, name: '  ');

    expect(fontSizeOfAddress(tester), 17);
    expect(find.text('SA'), findsOneWidget);
  });
}
