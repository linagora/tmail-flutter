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

void main() {
  setUpAll(() => Get.put(ResponsiveUtils()));
  tearDownAll(Get.reset);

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
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      final listEmailAddress = <EmailAddress>[];
      List<EmailAddress>? recipients;

      await tester.pumpWidget(makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: PrefixEmailAddress.to,
          listEmailAddress: listEmailAddress,
          imagePaths: ImagePaths(),
          maxWidth: 360,
          keyTagEditor: GlobalKey<TagsEditorState>(),
          controller: controller,
          focusNode: focusNode,
          onUpdateListEmailAddressAction: (_, addresses) => recipients = List.of(addresses),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), pasted);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(recipients?.map((recipient) => recipient.email), [email]);
      expect(
        tester.widget<MiddleEllipsisText>(find.descendant(
          of: find.byType(RecipientTagItemWidget),
          matching: find.byType(MiddleEllipsisText),
        )).text,
        label,
      );
    });
  }
}
