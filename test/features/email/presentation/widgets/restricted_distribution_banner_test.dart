import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/restricted_distribution_banner.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../../../../fixtures/widget_fixtures.dart';

final _banner = find.byKey(const ValueKey(UiKeys.restrictedDistributionBanner));

Future<void> _pumpBanner(
  WidgetTester tester, {
  RestrictedDistributionStatus status = RestrictedDistributionStatus.on,
  bool hasDrKeyword = true,
  Brightness brightness = Brightness.light,
}) async {
  final container = ProviderContainer.test(overrides: [
    restrictedDistributionStatusProvider.overrideWithValue(status),
  ]);
  await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
    providerContainer: container,
    child: Theme(
      data: ThemeData(brightness: brightness),
      child: RestrictedDistributionBanner(
        presentationEmail: PresentationEmail(keywords: {KeyWordIdentifier('dr'): hasDrKeyword}),
        imagePaths: ImagePaths(),
        isMobileResponsive: tester.view.physicalSize.width == 320,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('RestrictedDistributionBanner', () {
    testWidgets('should show the lock and one sentence for an email with dr', (tester) async {
      await _pumpBanner(tester);

      expect(_banner, findsOneWidget);
      expect(find.descendant(of: _banner, matching: find.byType(SvgPicture)), findsOneWidget);
      expect(
        find.text('Restricted distribution. It can’t be forwarded or printed; answers go in restricted distribution to the people of this conversation only.'),
        findsOneWidget,
      );
    });

    for (final (brightness, ink) in [(Brightness.light, const Color(0xFF1D212A)), (Brightness.dark, Colors.white)]) {
      testWidgets('should use a neutral fill on a ${brightness.name} surface', (tester) async {
        await _pumpBanner(tester, brightness: brightness);

        expect(tester.widget<Container>(_banner).color, ink.withValues(alpha: 0.05));
      });
    }

    testWidgets('should wrap its sentence without overflow on a narrow mobile screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpBanner(tester);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(_banner).width, lessThanOrEqualTo(320));
    });

    testWidgets('should not show for an email whose dr keyword is false', (tester) async {
      await _pumpBanner(tester, hasDrKeyword: false);

      expect(_banner, findsNothing);
    });

    testWidgets('should not show for an email with dr when the account has no dr label', (tester) async {
      await _pumpBanner(tester, status: RestrictedDistributionStatus.off);

      expect(_banner, findsNothing);
    });

    testWidgets('should not show for an email with dr while the dr label is not known', (tester) async {
      await _pumpBanner(tester, status: RestrictedDistributionStatus.unknown);

      expect(_banner, findsNothing);
    });
  });
}
