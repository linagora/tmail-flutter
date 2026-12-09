import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/sent_by_composer_widget.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  Future<void> pumpRow(WidgetTester tester, EmailAddress sender, {VoidCallback? onSendAnonymously}) async {
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      child: Scaffold(
        body: SentByComposerWidget(
          sender: sender,
          imagePaths: ImagePaths(),
          onSendAnonymously: onSendAnonymously ?? () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('SHOULD show the name and the address WHEN the writer has a name', (tester) async {
    await pumpRow(tester, EmailAddress('Writer', 'writer@domain.tld'));

    expect(find.text('Sent by:'), findsOneWidget);
    expect(find.text('Writer <writer@domain.tld>'), findsOneWidget);
  });

  testWidgets('SHOULD show only the address WHEN the writer has no name', (tester) async {
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'));

    expect(find.text('writer@domain.tld'), findsOneWidget);
  });

  testWidgets('SHOULD switch to sending anonymously WHEN the hide button is tapped', (tester) async {
    var hidden = 0;
    await pumpRow(tester, EmailAddress('Writer', 'writer@domain.tld'), onSendAnonymously: () => hidden++);

    await tester.tap(find.byKey(const Key(UiKeys.composerSentByHideButton)));

    expect(hidden, 1);
  });
}
