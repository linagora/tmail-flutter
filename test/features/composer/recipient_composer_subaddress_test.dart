import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/text/middle_ellipsis_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:super_tag_editor/tag_editor.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_tag_item_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

Widget makeTestableWidget({required Widget child}) {
  return GetMaterialApp(
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: LocalizationService.supportedLocales,
    home: Scaffold(body: child),
  );
}

Future<List<EmailAddress>> enterRecipient(
  WidgetTester tester,
  String input, {
  OnSuggestionEmailAddress? onSuggestionEmailAddress,
}) async {
  final controller = TextEditingController();
  final focusNode = FocusNode();
  addTearDown(controller.dispose);
  addTearDown(focusNode.dispose);
  final recipients = <EmailAddress>[];

  await tester.pumpWidget(makeTestableWidget(
    child: RecipientComposerWidget(
      prefix: PrefixEmailAddress.to,
      listEmailAddress: recipients,
      imagePaths: ImagePaths(),
      maxWidth: 360,
      keyTagEditor: GlobalKey<TagsEditorState>(),
      controller: controller,
      focusNode: focusNode,
      onSuggestionEmailAddress: onSuggestionEmailAddress,
    ),
  ));
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField), input);
  if (onSuggestionEmailAddress != null) {
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
  return recipients;
}

void main() {
  setUpAll(() => Get.put(ResponsiveUtils()));
  tearDownAll(Get.reset);

  for (final (pasted, email, label) in [
    ('<bob+My%20Folder@example.com>', 'bob+My%20Folder@example.com', 'bob [My Folder]'),
    (
      '<bob+C%C3%B4ng%20vi%E1%BB%87c@example.com>',
      'bob+C%C3%B4ng%20vi%E1%BB%87c@example.com',
      'bob [Công việc]',
    ),
    ('<bob+My Folder@example.com>', 'bob+My%20Folder@example.com', 'bob [My Folder]'),
  ]) {
    testWidgets('WHEN the folder address $pasted is entered\n'
        'the recipient SHOULD be $email and its chip SHOULD show $label', (tester) async {
      final recipients = await enterRecipient(tester, pasted);

      expect(recipients.map((recipient) => recipient.email), [email]);
      expect(
        tester.widget<MiddleEllipsisText>(find.descendant(
          of: find.byType(RecipientTagItemWidget),
          matching: find.byType(MiddleEllipsisText),
        )).text,
        label,
      );
    });
  }

  for (final (typed, recipient) in [
    ('bob+My%20Folder@example.com', EmailAddress('bob [My Folder]', 'bob+My%20Folder@example.com')),
    ('bob+My Folder@example.com', EmailAddress('bob [My Folder]', 'bob+My%20Folder@example.com')),
    ('bob+a%2Bb@example.com', EmailAddress('bob [a+b]', 'bob+a%2Bb@example.com')),
    // Receivers other than a folder may not decode these details.
    ('me+shop+2024@example.com', EmailAddress('me [shop+2024]', 'me+shop+2024@example.com')),
    ('leave+t=abc@list.com', EmailAddress('leave [t=abc]', 'leave+t=abc@list.com')),
    ('alice@example.com', EmailAddress('alice@example.com', 'alice@example.com')),
  ]) {
    testWidgets('WHEN $typed is entered while its suggestion is shown\n'
        'the recipient SHOULD be ${recipient.name} ${recipient.email}', (tester) async {
      final recipients = await enterRecipient(
        tester,
        typed,
        // The autocomplete returns a typed address with itself as name.
        onSuggestionEmailAddress: (query, {limit}) async => [EmailAddress(query, query)],
      );

      expect(recipients, [recipient]);
    });
  }

  for (final (typed, email) in [
    ('bob+My%20Folder@example.com', 'bob+My%20Folder@example.com'),
    ('me+shop+2024@example.com', 'me+shop+2024@example.com'),
    ('leave+t=abc@list.com', 'leave+t=abc@list.com'),
    ('bob+50%@example.com', 'bob+50%25@example.com'),
  ]) {
    testWidgets('WHEN $typed is entered without suggestion\n'
        'the recipient SHOULD be $email', (tester) async {
      final recipients = await enterRecipient(tester, typed);

      expect(recipients.map((recipient) => recipient.email), [email]);
    });
  }

  suggestedContactTests();
}

void suggestedContactTests() {
  for (final contact in [
    EmailAddress('Bob', 'bob+a=b@example.com'),
    EmailAddress('Bob', 'bob+My Folder@example.com'),
    // Named like the typed text.
    EmailAddress('bob', 'bob+My Folder@example.com'),
  ]) {
    testWidgets('WHEN the contact ${contact.name} ${contact.email} is suggested\n'
        'the recipient SHOULD keep that name and address', (tester) async {
      final recipients = await enterRecipient(
        tester,
        'bob',
        onSuggestionEmailAddress: (query, {limit}) async => [contact],
      );

      expect(recipients, [contact]);
    });
  }

  testWidgets('WHEN the suggestion is a contact named after its own address\n'
      'the recipient SHOULD keep the address of the contact', (tester) async {
    final contact = EmailAddress('leave+a+b@list.com', 'leave+a+b@list.com');

    final recipients = await enterRecipient(
      tester,
      'leave',
      onSuggestionEmailAddress: (query, {limit}) async => [contact],
    );

    expect(recipients, [contact]);
  });

  testWidgets('WHEN the address of a named contact is typed\n'
      'the recipient SHOULD keep the name and address of the contact', (tester) async {
    final contact = EmailAddress('Bob', 'bob+50%@example.com');

    final recipients = await enterRecipient(
      tester,
      'bob+50%@example.com',
      onSuggestionEmailAddress: (query, {limit}) async => [contact],
    );

    expect(recipients, [contact]);
  });
}
