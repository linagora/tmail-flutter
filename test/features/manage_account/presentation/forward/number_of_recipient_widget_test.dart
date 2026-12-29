import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/forward/widgets/number_of_recipient_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

void main() {
  tearDown(() => Intl.defaultLocale = null);

  Future<void> pump(WidgetTester tester, int numberOfRecipient) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en', 'US'),
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
        body: NumberOfRecipientWidget(numberOfRecipient: numberOfRecipient),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('NumberOfRecipientWidget', () {
    const labels = {0: '0 recipients', 1: '1 recipient', 2: '2 recipients'};

    labels.forEach((count, label) {
      testWidgets('shows "$label" for $count', (tester) async {
        await pump(tester, count);

        expect(find.text(label), findsOneWidget);
      });
    });
  });
}
