import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/recipient_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/sent_by_composer_widget.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  Future<void> pumpRow(WidgetTester tester, EmailAddress sender, {VoidCallback? onSendAnonymously, bool hideable = true, bool isLocked = true}) async {
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      child: Scaffold(
        body: SentByComposerWidget(
          sender: sender,
          imagePaths: ImagePaths(),
          onSendAnonymously: hideable ? onSendAnonymously ?? () {} : null,
          isLocked: isLocked,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('SHOULD show only the address WHEN the writer has a name', (tester) async {
    await pumpRow(tester, EmailAddress('Writer', 'writer@domain.tld'));

    expect(find.text('Sent by:'), findsOneWidget);
    expect(find.text('writer@domain.tld'), findsOneWidget);
    expect(find.textContaining('Writer'), findsNothing);
  });

  testWidgets('SHOULD draw the label and address with the To row text styles', (tester) async {
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'));

    expect(tester.widget<Text>(find.text('Sent by:')).style, RecipientComposerWidgetStyle.prefixLabelTextStyle);
    expect(tester.widget<Text>(find.text('writer@domain.tld')).style, RecipientComposerWidgetStyle.inputTextStyle);
  });

  testWidgets('SHOULD show a lock WHEN the line is set for me', (tester) async {
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'));

    expect(find.byKey(const Key(UiKeys.composerSentByLockIcon)), findsOneWidget);
  });

  testWidgets('SHOULD read the address as read-only to screen readers WHEN the line is set for me', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'));

    expect(tester.getSemantics(find.text('writer@domain.tld')), matchesSemantics(label: 'writer@domain.tld', isReadOnly: true));
    semantics.dispose();
  });

  testWidgets('SHOULD NOT read the address as read-only WHEN I chose the line myself', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'), hideable: false, isLocked: false);

    expect(tester.getSemantics(find.text('writer@domain.tld')), matchesSemantics(label: 'writer@domain.tld'));
    semantics.dispose();
  });

  testWidgets('SHOULD NOT show a lock WHEN I chose the line myself', (tester) async {
    await pumpRow(tester, EmailAddress(null, 'writer@domain.tld'), hideable: false, isLocked: false);

    expect(find.text('writer@domain.tld'), findsOneWidget);
    expect(find.byKey(const Key(UiKeys.composerSentByLockIcon)), findsNothing);
  });

  testWidgets('SHOULD switch to sending anonymously WHEN the hide button is tapped', (tester) async {
    var hidden = 0;
    await pumpRow(tester, EmailAddress('Writer', 'writer@domain.tld'), onSendAnonymously: () => hidden++);

    await tester.tap(find.byKey(const Key(UiKeys.composerSentByHideButton)));

    expect(hidden, 1);
  });

  testWidgets('SHOULD show no hide button WHEN the writer cannot be hidden', (tester) async {
    await pumpRow(tester, EmailAddress('Writer', 'writer@domain.tld'), hideable: false);

    expect(find.text('writer@domain.tld'), findsOneWidget);
    expect(find.byKey(const Key(UiKeys.composerSentByHideButton)), findsNothing);
  });
}
