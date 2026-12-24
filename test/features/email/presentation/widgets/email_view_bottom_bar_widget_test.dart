import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_view_bottom_bar_widget.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  PresentationEmail makeEmail({required bool hasDrKeyword}) => PresentationEmail(
        from: {EmailAddress('Alice', 'alice@example.com')},
        to: {EmailAddress('Bob', 'bob@example.com')},
        keywords: {if (hasDrKeyword) KeyWordIdentifier('dr'): true},
      );

  Future<void> pumpBottomBar(
    WidgetTester tester, {
    required RestrictedDistributionStatus status,
    required bool hasDrKeyword,
  }) async {
    final container = ProviderContainer.test(overrides: [
      restrictedDistributionStatusProvider.overrideWithValue(status),
    ]);
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: container,
      child: EmailViewBottomBarWidget(
        imagePaths: ImagePaths(),
        responsiveUtils: ResponsiveUtils(),
        presentationEmail: makeEmail(hasDrKeyword: hasDrKeyword),
        emailLoaded: EmailLoaded(
          htmlContent: '',
          attachments: const [],
          inlineImages: const [],
        ),
        ownerEmailAddresses: const {'bob@example.com'},
        emailActionCallback: (_, __) {},
      ),
    ));
    await tester.pumpAndSettle();
  }

  final forwardButton = find.byKey(const Key('forward_email_button'));
  final replyButton = find.byKey(const Key('reply_email_button'));

  group('EmailViewBottomBarWidget', () {
    for (final status in [RestrictedDistributionStatus.on, RestrictedDistributionStatus.unknown]) {
      testWidgets('should not offer Forward for an email with dr while the status is ${status.name}', (tester) async {
        await pumpBottomBar(tester, status: status, hasDrKeyword: true);

        expect(forwardButton, findsNothing);
        expect(replyButton, findsOneWidget);
      });
    }

    testWidgets('should offer Forward for an email with dr when the account has no dr label', (tester) async {
      await pumpBottomBar(tester, status: RestrictedDistributionStatus.off, hasDrKeyword: true);

      expect(forwardButton, findsOneWidget);
    });

    testWidgets('should offer Forward for an email without dr', (tester) async {
      await pumpBottomBar(tester, status: RestrictedDistributionStatus.on, hasDrKeyword: false);

      expect(forwardButton, findsOneWidget);
      expect(replyButton, findsOneWidget);
    });
  });
}
