import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/restricted_distribution_banner.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  final banner = find.byKey(const ValueKey(UiKeys.restrictedDistributionBanner));

  Future<void> pumpBanner(
    WidgetTester tester, {
    required RestrictedDistributionStatus status,
    required Map<KeyWordIdentifier, bool> keywords,
    Brightness brightness = Brightness.light,
  }) async {
    final container = ProviderContainer.test(overrides: [
      restrictedDistributionStatusProvider.overrideWithValue(status),
    ]);
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: container,
      child: Theme(
        data: ThemeData(brightness: brightness),
        child: RestrictedDistributionBanner(presentationEmail: PresentationEmail(keywords: keywords)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('RestrictedDistributionBanner', () {
    testWidgets('should show its title and message for an email with dr', (tester) async {
      await pumpBanner(tester, status: RestrictedDistributionStatus.on, keywords: {KeyWordIdentifier('dr'): true});

      expect(banner, findsOneWidget);
      expect(find.text('Restricted distribution'), findsOneWidget);
      expect(find.text('This message can be neither forwarded nor printed. An answer is sent in restricted distribution as well, to the participants of the conversation only.'), findsOneWidget);
    });

    testWidgets('should use the info tint of the React client on a light surface', (tester) async {
      await pumpBanner(tester, status: RestrictedDistributionStatus.on, keywords: {KeyWordIdentifier('dr'): true});

      final alert = tester.widget<LinagoraAlert>(banner);
      expect(alert.accentColor, const Color(0xFF00BFA5));
      expect(alert.backgroundColor, const Color(0xFF00BFA5).withValues(alpha: 0.12));
    });

    testWidgets('should use the info tint of the React client on a dark surface', (tester) async {
      await pumpBanner(
        tester,
        status: RestrictedDistributionStatus.on,
        keywords: {KeyWordIdentifier('dr'): true},
        brightness: Brightness.dark,
      );

      final alert = tester.widget<LinagoraAlert>(banner);
      expect(alert.accentColor, const Color(0xFF4EE2E5));
      expect(alert.backgroundColor, const Color(0xFF4EE2E5).withValues(alpha: 0.24));
    });

    testWidgets('should not show for an email whose dr keyword is false', (tester) async {
      await pumpBanner(tester, status: RestrictedDistributionStatus.on, keywords: {KeyWordIdentifier('dr'): false});

      expect(banner, findsNothing);
    });

    testWidgets('should not show for an email with dr when the account has no dr label', (tester) async {
      await pumpBanner(tester, status: RestrictedDistributionStatus.off, keywords: {KeyWordIdentifier('dr'): true});

      expect(banner, findsNothing);
    });

    testWidgets('should not show for an email with dr while the dr label is not known', (tester) async {
      await pumpBanner(tester, status: RestrictedDistributionStatus.unknown, keywords: {KeyWordIdentifier('dr'): true});

      expect(banner, findsNothing);
    });
  });
}
