import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/utc_date.dart';
import 'package:jmap_dart_client/jmap/mail/vacation/vacation_response.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/extensions/vacation_response_extension.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

void main() {
  Future<String> messageFor(
    WidgetTester tester,
    Locale locale,
    VacationResponse vacation,
  ) async {
    late String message;
    await tester.pumpWidget(MaterialApp(
      locale: locale,
      supportedLocales: LocalizationService.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(builder: (context) {
        message = vacation.getNotificationMessage(context);
        return const SizedBox.shrink();
      }),
    ));
    await tester.pumpAndSettle();
    return message;
  }

  final waiting = VacationResponse(
    isEnabled: true,
    fromDate: UTCDate(DateTime(2100, 12, 7, 15, 4)),
  );
  final stopped = VacationResponse(
    isEnabled: true,
    toDate: UTCDate(DateTime(2020, 1, 4, 9, 5)),
  );

  testWidgets('Japanese writes the start and end dates year first', (tester) async {
    const japanese = Locale('ja', 'JP');

    expect(await messageFor(tester, japanese, waiting), contains('2100年12月7日 15:04'));
    expect(await messageFor(tester, japanese, stopped), contains('2020年1月4日 9:05'));
  });

  testWidgets('English keeps its date format', (tester) async {
    expect(
      await messageFor(tester, const Locale('en', 'US'), waiting),
      contains('Dec 7, 2100 3:04'),
    );
  });
}
