import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/mailbox_app_bar.dart';

void main() {
  Future<void> pumpAppBar(WidgetTester tester, {String? contactName}) {
    Get.put<ImagePaths>(ImagePaths());
    addTearDown(Get.reset);
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MailboxAppBar(
          imagePaths: ImagePaths(),
          username: 'user@example.com',
          contactName: contactName,
          openSettingsAction: () {},
        ),
      ),
    ));
  }

  testWidgets('takes the avatar initials from my contact name', (tester) async {
    await pumpAppBar(tester, contactName: ' Sam Taylor ');

    expect(find.text('ST'), findsOneWidget);
    expect(find.text('US'), findsNothing);
  });

  testWidgets('takes the avatar initials from my address without a contact name', (tester) async {
    await pumpAppBar(tester, contactName: '  ');

    expect(find.text('US'), findsOneWidget);
  });

  testWidgets('takes the avatar initials from my address when my contact name has no letter', (tester) async {
    await pumpAppBar(tester, contactName: '\u{1F600} \u{1F680}');

    expect(find.text('US'), findsOneWidget);
  });
}
