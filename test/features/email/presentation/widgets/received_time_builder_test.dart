import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/utc_date.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/received_time_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

void main() {
  Future<void> pumpReceivedTime(WidgetTester tester, Locale locale) async {
    await tester.pumpWidget(MaterialApp(
      locale: locale,
      supportedLocales: LocalizationService.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ReceivedTimeBuilder(
        emailSelected: PresentationEmail(
          receivedAt: UTCDate(DateTime(2020, 12, 7, 15, 4)),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('writes the date year first in Japanese', (tester) async {
    await pumpReceivedTime(tester, const Locale('ja', 'JP'));

    expect(find.text('2020年12月7日 15:04'), findsOneWidget);
  });

  testWidgets('keeps the day-first date in English', (tester) async {
    await pumpReceivedTime(tester, const Locale('en', 'US'));

    expect(find.text('07 dec 2020, 03:04 pm'), findsOneWidget);
  });
}
