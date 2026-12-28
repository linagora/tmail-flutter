import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/text/middle_ellipsis_text.dart';
import 'package:core/utils/app_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:super_tag_editor/tag_editor.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/draggable_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/prefix_recipient_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/suggestion_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_suggestion_item_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_tag_item_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/language_code_constants.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

void main() {
  group('recipient_composer_widget test', () {
    final imagePaths = ImagePaths();
    final keyEmailTagEditor = GlobalKey<TagsEditorState>();
    const prefix = PrefixEmailAddress.to;

    setUpAll(() {
      Get.put(ResponsiveUtils());
    });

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

    testWidgets('RecipientComposerWidget renders correctly', (tester) async {
      final listEmailAddress = <EmailAddress>[];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final recipientComposerWidgetFinder = find.byType(RecipientComposerWidget);

      expect(recipientComposerWidgetFinder, findsOneWidget);
    });

    testWidgets('RecipientComposerWidget renders list email address correctly', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress(null, 'test1@dev.com'),
        EmailAddress(null, 'test2@dev.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      expect(find.byType(RecipientTagItemWidget), findsNWidgets(2));
    });

    Color tagBorderColor(WidgetTester tester, int index) {
      final Container tagContainer = tester.widget(
        find.byKey(Key('recipient_tag_item_${prefix.name}_$index')),
      );
      final decoration = tagContainer.decoration as BoxDecoration;
      return (decoration.border as Border).top.color;
    }

    testWidgets('WHEN the server reported an address as an invalid recipient\n'
        'RecipientTagItemWidget should only mark that address as invalid', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress(null, 'Rejected@dev.com'),
        EmailAddress(null, 'accepted@dev.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          invalidRecipients: const {'rejected@dev.com'},
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      expect(tagBorderColor(tester, 0), AppColor.colorBorderEmailAddressInvalid);
      expect(tagBorderColor(tester, 1), AppColor.grayBackgroundColor);
    });

    testWidgets('RecipientTagItemWidget should have a `maxWidth` equal to the default `maxWidth`', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));

      final Container recipientTagItemWidget = tester.widget(recipientTagItemWidgetFinder);

      expect(recipientTagItemWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidget.constraints!.maxWidth, 267);
    });

    testWidgets('WHEN EmailAddress has address is not empty AND display name is not empty\n'
        'RecipientTagItemWidget should have all the components (AvatarIcon, Label, DeleteIcon)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));
      final labelRecipientTagItemWidgetFinder = find.byKey(Key('label_recipient_tag_item_${prefix.name}_0'));
      final deleteIconRecipientTagItemWidgetFinder = find.byKey(Key('delete_icon_recipient_tag_item_${prefix.name}_0'));
      final avatarIconRecipientTagItemWidgetFinder = find.byKey(Key('avatar_icon_recipient_tag_item_${prefix.name}_0'));

      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);
      final Size labelRecipientTagItemWidgetSize = tester.getSize(labelRecipientTagItemWidgetFinder);
      final Size deleteIconRecipientTagItemWidgetSize = tester.getSize(deleteIconRecipientTagItemWidgetFinder);
      final Size avatarIconRecipientTagItemWidgetSize = tester.getSize(avatarIconRecipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: TagSize = $recipientTagItemWidgetSize | LabelTagSize = $labelRecipientTagItemWidgetSize | DeleteIconTagSize = $deleteIconRecipientTagItemWidgetSize | AvatarIconTagSize = $avatarIconRecipientTagItemWidgetSize');

      expect(labelRecipientTagItemWidgetFinder, findsOneWidget);
      expect(deleteIconRecipientTagItemWidgetFinder, findsOneWidget);
      expect(avatarIconRecipientTagItemWidgetFinder, findsOneWidget);

      expect(
        labelRecipientTagItemWidgetSize.width + deleteIconRecipientTagItemWidgetSize.width + avatarIconRecipientTagItemWidgetSize.width,
        lessThan(recipientTagItemWidgetSize.width)
      );
    });

    testWidgets('ToRecipientComponentWidget should have all the components (PrefixLabel, RecipientTagItemWidget)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));

      final Size prefixRecipientComposerWidgetSize = tester.getSize(prefixRecipientComposerWidgetFinder);
      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: PrefixLabelSize = $prefixRecipientComposerWidgetSize | TagSize = $recipientTagItemWidgetSize');

      expect(prefixRecipientComposerWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidgetFinder, findsOneWidget);
      expect(
        prefixRecipientComposerWidgetSize.width + recipientTagItemWidgetSize.width,
        lessThan(360)
      );
    });

    testWidgets('WHEN EmailAddress has address is too long AND display name is NULL\n'
        'RecipientTagItemWidget should have all the components (Label, DeleteIcon)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress(null, 'test123456789123456789@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 392.7,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));
      final labelRecipientTagItemWidgetFinder = find.byKey(Key('label_recipient_tag_item_${prefix.name}_0'));
      final deleteIconRecipientTagItemWidgetFinder = find.byKey(Key('delete_icon_recipient_tag_item_${prefix.name}_0'));

      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);
      final Size labelRecipientTagItemWidgetSize = tester.getSize(labelRecipientTagItemWidgetFinder);
      final Size deleteIconRecipientTagItemWidgetSize = tester.getSize(deleteIconRecipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: TagSize = $recipientTagItemWidgetSize | LabelTagSize = $labelRecipientTagItemWidgetSize | DeleteIconTagSize = $deleteIconRecipientTagItemWidgetSize');

      expect(recipientTagItemWidgetFinder, findsOneWidget);
      expect(labelRecipientTagItemWidgetFinder, findsOneWidget);
      expect(deleteIconRecipientTagItemWidgetFinder, findsOneWidget);

      expect(
          labelRecipientTagItemWidgetSize.width + deleteIconRecipientTagItemWidgetSize.width,
          lessThan(recipientTagItemWidgetSize.width)
      );
    });

    testWidgets('WHEN EmailAddress has address is too long AND display name is too long\n'
        'RecipientTagItemWidget should have all the components (AvatarIcon, Label, DeleteIcon)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test12345678912345678909123456789', 'test1234567891234567895678909123456789@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 392.7,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));
      final labelRecipientTagItemWidgetFinder = find.byKey(Key('label_recipient_tag_item_${prefix.name}_0'));
      final deleteIconRecipientTagItemWidgetFinder = find.byKey(Key('delete_icon_recipient_tag_item_${prefix.name}_0'));
      final avatarIconRecipientTagItemWidgetFinder = find.byKey(Key('avatar_icon_recipient_tag_item_${prefix.name}_0'));

      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);
      final Size labelRecipientTagItemWidgetSize = tester.getSize(labelRecipientTagItemWidgetFinder);
      final Size deleteIconRecipientTagItemWidgetSize = tester.getSize(deleteIconRecipientTagItemWidgetFinder);
      final Size avatarIconRecipientTagItemWidgetSize = tester.getSize(avatarIconRecipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: TagSize = $recipientTagItemWidgetSize | LabelTagSize = $labelRecipientTagItemWidgetSize | DeleteIconTagSize = $deleteIconRecipientTagItemWidgetSize | AvatarIconTagSize = $avatarIconRecipientTagItemWidgetSize');

      expect(labelRecipientTagItemWidgetFinder, findsOneWidget);
      expect(deleteIconRecipientTagItemWidgetFinder, findsOneWidget);
      expect(avatarIconRecipientTagItemWidgetFinder, findsOneWidget);

      expect(
        labelRecipientTagItemWidgetSize.width + deleteIconRecipientTagItemWidgetSize.width + avatarIconRecipientTagItemWidgetSize.width,
        lessThan(recipientTagItemWidgetSize.width)
      );
    });

    testWidgets('WHEN To has multiple recipients AND expandMode is COLLAPSE\n'
        'RecipientTagItemWidget should have all the components (AvatarIcon, Label, DeleteIcon)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
        EmailAddress('test2', 'test2@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));

      final Size prefixRecipientComposerWidgetSize = tester.getSize(prefixRecipientComposerWidgetFinder);
      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: PrefixLabelSize = $prefixRecipientComposerWidgetSize | TagSize = $recipientTagItemWidgetSize');

      expect(prefixRecipientComposerWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidgetFinder, findsOneWidget);
      expect(
        prefixRecipientComposerWidgetSize.width + recipientTagItemWidgetSize.width,
        lessThan(360)
      );

      final labelRecipientTagItemWidgetFinder = find.byKey(Key('label_recipient_tag_item_${prefix.name}_0'));
      final deleteIconRecipientTagItemWidgetFinder = find.byKey(Key('delete_icon_recipient_tag_item_${prefix.name}_0'));
      final avatarIconRecipientTagItemWidgetFinder = find.byKey(Key('avatar_icon_recipient_tag_item_${prefix.name}_0'));

      final Size labelRecipientTagItemWidgetSize = tester.getSize(labelRecipientTagItemWidgetFinder);
      final Size deleteIconRecipientTagItemWidgetSize = tester.getSize(deleteIconRecipientTagItemWidgetFinder);
      final Size avatarIconRecipientTagItemWidgetSize = tester.getSize(avatarIconRecipientTagItemWidgetFinder);

      log('recipient_composer_widget_test::main: LabelTagSize = $labelRecipientTagItemWidgetSize | DeleteIconTagSize = $deleteIconRecipientTagItemWidgetSize | AvatarIconTagSize = $avatarIconRecipientTagItemWidgetSize');

      expect(labelRecipientTagItemWidgetFinder, findsOneWidget);
      expect(deleteIconRecipientTagItemWidgetFinder, findsOneWidget);
      expect(avatarIconRecipientTagItemWidgetFinder, findsOneWidget);

      final totalSizeOfAllComponents = labelRecipientTagItemWidgetSize.width +
        deleteIconRecipientTagItemWidgetSize.width +
        avatarIconRecipientTagItemWidgetSize.width;

      expect(
        totalSizeOfAllComponents,
        lessThan(recipientTagItemWidgetSize.width)
      );
    });

    testWidgets('WHEN To has multiple recipients AND expandMode is EXPAND\n'
        'RecipientTagItemWidget should have all the components (AvatarIcon, Label, DeleteIcon)', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
        EmailAddress('test2', 'test2@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final recipientTagItemWidgetFinder = find.byType(RecipientTagItemWidget);

      expect(prefixRecipientComposerWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidgetFinder, findsNWidgets(2));
    });

    testWidgets('WHEN EmailAddress has address is too long AND display name is NULL\n'
        'RecipientTagItemWidget SHOULD have text that overflows', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress(null, 'test12345678901234567890@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final labelRecipientTagItemWidgetFinder = find.byKey(Key('label_recipient_tag_item_${prefix.name}_0'));

      final labelRecipientTagItemWidget = tester.widget<MiddleEllipsisText>(labelRecipientTagItemWidgetFinder);
      final labelTagWidth = tester.getSize(labelRecipientTagItemWidgetFinder).width;

      final TextPainter textPainter = TextPainter(
        maxLines: 1,
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: labelRecipientTagItemWidget.text,
          style: labelRecipientTagItemWidget.style,
        ),
      );
      textPainter.layout(maxWidth: labelTagWidth);
      bool isExceededTextOverflow = textPainter.didExceedMaxLines;
      log('recipient_composer_widget_test::main: LABEL_TAB_WIDTH = $labelTagWidth | TextPainterWidth = ${textPainter.width} | isExceededTextOverflow = $isExceededTextOverflow');

      expect(isExceededTextOverflow, equals(true));
    });

    testWidgets('ToRecipientComponentWidget should display prefix To label correctly when the locale is fr-FR', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      Get.updateLocale(const Locale(LanguageCodeConstants.french, 'FR'));

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final prefixRecipientComposerWidget = tester.widget<Text>(prefixRecipientComposerWidgetFinder);

      log('recipient_composer_widget_test::main: PREFIX_LABEL = ${prefixRecipientComposerWidget.data}');

      expect(prefixRecipientComposerWidget.data, equals('À:'));
    });

    testWidgets('ToRecipientComponentWidget should display prefix To label correctly when the locale is vi-VN', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      Get.updateLocale(const Locale(LanguageCodeConstants.vietnamese, 'VN'));

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final prefixRecipientComposerWidget = tester.widget<Text>(prefixRecipientComposerWidgetFinder);

      log('recipient_composer_widget_test::main: PREFIX_LABEL = ${prefixRecipientComposerWidget.data}');

      expect(prefixRecipientComposerWidget.data, equals('Đến:'));
    });

    testWidgets('ToRecipientComponentWidget should have all the components (PrefixLabel, RecipientTagItemWidget, ExpandButton) on mobile platform', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      // Native mobile (no isTestingForWeb): compact expand button, no inline buttons.
      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          prefixRootState: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
          toState: PrefixRecipientState.enabled,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));

      final Size prefixRecipientComposerWidgetSize = tester.getSize(prefixRecipientComposerWidgetFinder);
      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);

      expect(prefixRecipientComposerWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidgetFinder, findsOneWidget);

      log('recipient_composer_widget_test::main: PrefixLabelSize = $prefixRecipientComposerWidgetSize | TagSize = $recipientTagItemWidgetSize');

      final recipientExpandButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_expand_button'));

      final Size recipientExpandButtonSize = tester.getSize(recipientExpandButtonFinder);

      log('recipient_composer_widget_test::main: ExpandButtonSize = $recipientExpandButtonSize');

      expect(recipientExpandButtonFinder, findsOneWidget);

      final totalComponentsSize = prefixRecipientComposerWidgetSize.width
        + recipientTagItemWidgetSize.width
        + recipientExpandButtonSize.width;

      log('recipient_composer_widget_test::main: totalComponentsSize = $totalComponentsSize');

      expect(totalComponentsSize, lessThan(360));

      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('ToRecipientComponentWidget should have all the components (PrefixLabel, RecipientTagItemWidget, FromButton, CCButton, BccButton, ReplyToButton) on web platform', (tester) async {
      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          prefixRootState: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
          isTestingForWeb: true,
          toState: PrefixRecipientState.enabled,
        ),
      );

      await tester.pumpWidget(widget);

      await tester.pumpAndSettle();

      final prefixRecipientComposerWidgetFinder = find.byKey(Key('prefix_${prefix.name}_recipient_composer_widget'));
      final recipientTagItemWidgetFinder = find.byKey(Key('recipient_tag_item_${prefix.name}_0'));

      final Size prefixRecipientComposerWidgetSize = tester.getSize(prefixRecipientComposerWidgetFinder);
      final Size recipientTagItemWidgetSize = tester.getSize(recipientTagItemWidgetFinder);

      expect(prefixRecipientComposerWidgetFinder, findsOneWidget);
      expect(recipientTagItemWidgetFinder, findsOneWidget);

      log('recipient_composer_widget_test::main: PrefixLabelSize = $prefixRecipientComposerWidgetSize | TagSize = $recipientTagItemWidgetSize');

      final recipientFromButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_from_button'));
      final recipientCcButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_cc_button'));
      final recipientBccButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_bcc_button'));

      final Size recipientFromButtonSize = tester.getSize(recipientFromButtonFinder);
      final Size recipientCcButtonSize = tester.getSize(recipientCcButtonFinder);
      final Size recipientBccButtonSize = tester.getSize(recipientBccButtonFinder);

      log('recipient_composer_widget_test::main: FromButtonSize = $recipientFromButtonSize | CcButtonSize = $recipientCcButtonSize | BccButtonSize = $recipientBccButtonSize');

      expect(recipientFromButtonFinder, findsOneWidget);
      expect(recipientCcButtonFinder, findsOneWidget);
      expect(recipientBccButtonFinder, findsOneWidget);
      // Web wide is inline-only: the compact expand button must NOT also render
      // (guards mutual exclusivity between the two recipient-add affordances).
      expect(find.byKey(Key('prefix_${prefix.name}_recipient_expand_button')), findsNothing);
    });

    testWidgets('WHEN on a native (non-web) tablet-width screen (>= 600)\n'
        'To field SHOULD show the expand chevron (same as mobile) and NO inline Cc/Bcc buttons', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          prefixRootState: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 900,
          keyTagEditor: keyEmailTagEditor,
          toState: PrefixRecipientState.enabled,
        ),
      );

      await tester.pumpWidget(widget);
      await tester.pumpAndSettle();

      final recipientExpandButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_expand_button'));
      final recipientCcButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_cc_button'));
      final recipientBccButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_bcc_button'));

      expect(recipientExpandButtonFinder, findsOneWidget);
      expect(recipientCcButtonFinder, findsNothing);
      expect(recipientBccButtonFinder, findsNothing);
    });

    testWidgets('WHEN on web with a narrow (< 600) window (web-responsive)\n'
        'To field SHOULD show the expand chevron and NO inline Cc/Bcc buttons', (tester) async {
      // Simulate web (isTestingForWeb) at a phone-width window: the inline
      // buttons collapse to the compact expand chevron, same as mobile.
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final listEmailAddress = <EmailAddress>[
        EmailAddress('test1', 'test1@example.com'),
      ];

      final widget = makeTestableWidget(
        child: RecipientComposerWidget(
          prefix: prefix,
          prefixRootState: prefix,
          listEmailAddress: listEmailAddress,
          imagePaths: imagePaths,
          maxWidth: 360,
          keyTagEditor: keyEmailTagEditor,
          isTestingForWeb: true,
          toState: PrefixRecipientState.enabled,
        ),
      );

      await tester.pumpWidget(widget);
      await tester.pumpAndSettle();

      final recipientExpandButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_expand_button'));
      final recipientCcButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_cc_button'));
      final recipientBccButtonFinder = find.byKey(Key('prefix_${prefix.name}_recipient_bcc_button'));

      expect(recipientExpandButtonFinder, findsOneWidget);
      expect(recipientCcButtonFinder, findsNothing);
      expect(recipientBccButtonFinder, findsNothing);
    });

    group('WHEN recipients cannot be added', () {
      Widget lockedRecipients({
        required List<EmailAddress> listEmailAddress,
        bool isTestingForWeb = false,
        OnUpdateListEmailAddressAction? onUpdateListEmailAddressAction,
      }) {
        return makeTestableWidget(
          child: RecipientComposerWidget(
            prefix: prefix,
            prefixRootState: prefix,
            listEmailAddress: listEmailAddress,
            imagePaths: imagePaths,
            maxWidth: 360,
            keyTagEditor: keyEmailTagEditor,
            isTestingForWeb: isTestingForWeb,
            toState: PrefixRecipientState.enabled,
            canAddRecipients: false,
            onUpdateListEmailAddressAction: onUpdateListEmailAddressAction,
          ),
        );
      }

      testWidgets('should offer no button to add a field or a recipient', (tester) async {
        await tester.pumpWidget(lockedRecipients(
          listEmailAddress: [EmailAddress('test1', 'test1@example.com')],
          isTestingForWeb: true,
        ));
        await tester.pumpAndSettle();

        expect(find.byKey(Key('prefix_${prefix.name}_recipient_cc_button')), findsNothing);
        expect(find.byKey(Key('prefix_${prefix.name}_recipient_bcc_button')), findsNothing);
        expect(find.byKey(Key('prefix_${prefix.name}_recipient_reply_to_button')), findsNothing);
        expect(find.byType(DragTarget<DraggableEmailAddress>), findsNothing);
        expect(tester.widget<TagEditor>(find.byWidgetPredicate((widget) => widget is TagEditor)).enabled, isFalse);
      });

      testWidgets('should still offer the From field on a wide web window', (tester) async {
        tester.view.physicalSize = const Size(1600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(lockedRecipients(
          listEmailAddress: [EmailAddress('test1', 'test1@example.com')],
          isTestingForWeb: true,
        ));
        await tester.pumpAndSettle();

        expect(find.byKey(Key('prefix_${prefix.name}_recipient_from_button')), findsOneWidget);
        expect(find.byKey(Key('prefix_${prefix.name}_recipient_cc_button')), findsNothing);
      });

      testWidgets('should still offer the expand button that reaches the From field', (tester) async {
        await tester.pumpWidget(lockedRecipients(
          listEmailAddress: [EmailAddress('test1', 'test1@example.com')],
        ));
        await tester.pumpAndSettle();

        expect(find.byKey(Key('prefix_${prefix.name}_recipient_expand_button')), findsOneWidget);
      });

      testWidgets('should add no recipient through any add path', (tester) async {
        final listEmailAddress = [EmailAddress('test1', 'test1@example.com')];
        final updatedLists = <List<EmailAddress>>[];
        await tester.pumpWidget(lockedRecipients(
          listEmailAddress: listEmailAddress,
          onUpdateListEmailAddressAction: (_, newList) => updatedLists.add(List.of(newList)),
        ));
        await tester.pumpAndSettle();
        final tagEditorFinder = find.byWidgetPredicate((widget) => widget is TagEditor<SuggestionEmailAddress>);
        final tagEditor = tester.widget<TagEditor<SuggestionEmailAddress>>(tagEditorFinder);
        final suggestion = SuggestionEmailAddress(EmailAddress(null, 'added@example.com'), state: SuggestionEmailState.valid);

        tagEditor.onSubmitted!('added@example.com');
        tagEditor.onTagChanged('added@example.com,');
        tagEditor.onSelectOptionAction!(suggestion);
        final suggestionItem = tagEditor.suggestionBuilder(
          tester.element(tagEditorFinder),
          tester.state<TagsEditorState<SuggestionEmailAddress>>(tagEditorFinder),
          suggestion, 0, 1, false, null,
        ) as RecipientSuggestionItemWidget;
        suggestionItem.onSelectedAction!(suggestion.emailAddress);
        // Lets the one-second suggestion timer that onTagChanged starts run out on the fake clock.
        await tester.pump(const Duration(seconds: 1));

        expect(listEmailAddress, [EmailAddress('test1', 'test1@example.com')]);
        expect(updatedLists, everyElement([EmailAddress('test1', 'test1@example.com')]));
      });

      testWidgets('should still remove a recipient', (tester) async {
        List<EmailAddress>? updatedList;
        await tester.pumpWidget(lockedRecipients(
          listEmailAddress: [
            EmailAddress('test1', 'test1@example.com'),
            EmailAddress('test2', 'test2@example.com'),
          ],
          onUpdateListEmailAddressAction: (_, newList) => updatedList = List.of(newList),
        ));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(Key('delete_icon_recipient_tag_item_${prefix.name}_0')));
        await tester.pumpAndSettle();

        expect(updatedList, [EmailAddress('test2', 'test2@example.com')]);
      });
    });
  });
}
