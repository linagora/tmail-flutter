import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/menu/settings/setting_user_info_widget.dart';

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('shows the name above the address', (tester) async {
    await tester.pumpWidget(app(SettingUserInfoWidget(
      ownEmailAddress: 'user1@example.com',
      ownDisplayName: 'Sam Taylor',
      imagePaths: ImagePaths(),
    )));

    expect(find.text('Sam Taylor'), findsOneWidget);
    expect(find.text('user1@example.com'), findsOneWidget);
    expect(find.text('ST'), findsOneWidget);
  });

  testWidgets('shows the address alone without a name', (tester) async {
    await tester.pumpWidget(app(SettingUserInfoWidget(
      ownEmailAddress: 'user1@example.com',
      imagePaths: ImagePaths(),
    )));

    expect(find.text('user1@example.com'), findsOneWidget);
    expect(find.text('US'), findsOneWidget);
  });
}
