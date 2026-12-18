import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/information_sender_and_receiver_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

void main() {
  Widget makeTestableWidget({required Widget child}) {
    return GetMaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      locale: LocalizationService.defaultLocale,
      home: Scaffold(body: child),
    );
  }

  group('InformationSenderAndReceiverBuilder Sent by line:', () {
    final teamAddress = EmailAddress('Team', 'team@domain.tld');
    final writerAddress = EmailAddress('Writer', 'writer@domain.tld');
    final recipientAddress = EmailAddress(null, 'reader@domain.tld');
    final responsiveUtils = ResponsiveUtils();
    final imagePaths = ImagePaths();

    setUp(() {
      Get.put(imagePaths);
      Get.put(responsiveUtils);
    });

    tearDown(Get.reset);

    Future<void> pumpEmail(WidgetTester tester, Set<EmailAddress> sender) async {
      await tester.pumpWidget(makeTestableWidget(
        child: InformationSenderAndReceiverBuilder(
          emailSelected: PresentationEmail(
            id: EmailId(Id('a123')),
            from: {teamAddress},
            to: {recipientAddress},
          ),
          emailLoaded: EmailLoaded(
            htmlContent: '',
            attachments: const [],
            inlineImages: const [],
            emailCurrent: Email(sender: sender),
          ),
          responsiveUtils: responsiveUtils,
          imagePaths: imagePaths,
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('SHOULD show the writer WHEN Sender differs from From', (tester) async {
      await pumpEmail(tester, {writerAddress});

      expect(find.text('Sent by:'), findsOneWidget);
      expect(find.text('Writer <writer@domain.tld>'), findsOneWidget);
    });

    testWidgets('SHOULD draw the Sent by line like the To line WHEN Sender differs from From', (tester) async {
      await pumpEmail(tester, {writerAddress});

      final sentByLabel = tester.widget<Text>(find.text('Sent by:'));
      final toLabel = tester.widget<Text>(find.text('To:'));
      final sentByAddress = tester.widget<Text>(find.text('Writer <writer@domain.tld>'));
      final toAddress = tester.widget<Text>(find.text('reader@domain.tld'));
      expect(sentByLabel.style, toLabel.style);
      expect(sentByAddress.style, toAddress.style);
      expect(
        tester.getTopLeft(find.text('Writer <writer@domain.tld>')).dx -
            tester.getTopLeft(find.text('Sent by:')).dx,
        greaterThan(0),
      );
      expect(
        tester.getCenter(find.text('Sent by:')).dy,
        tester.getCenter(find.text('Writer <writer@domain.tld>')).dy,
      );
    });

    testWidgets('SHOULD NOT show the line WHEN Sender is the From address', (tester) async {
      await pumpEmail(tester, {teamAddress});

      expect(find.byKey(const Key(UiKeys.emailSentByLine)), findsNothing);
    });

    testWidgets('SHOULD NOT show the line WHEN the email has no Sender', (tester) async {
      await pumpEmail(tester, {});

      expect(find.byKey(const Key(UiKeys.emailSentByLine)), findsNothing);
    });
  });
}
