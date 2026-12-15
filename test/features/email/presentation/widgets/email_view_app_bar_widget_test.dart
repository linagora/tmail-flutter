import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_view_app_bar_widget.dart';

import '../../../../fixtures/widget_fixtures.dart';

void main() {
  final imagePaths = ImagePaths();
  final printButton = find.byWidgetPredicate(
    (widget) => widget is TMailButtonWidget && widget.icon == imagePaths.icPrinter,
  );

  setUp(() {
    Get.put(imagePaths);
    Get.put(ResponsiveUtils());
    PlatformInfo.isTestingForWeb = true;
    PlatformInfo.isTestingForCanvasKit = true;
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    PlatformInfo.isTestingForCanvasKit = false;
    Get.reset();
  });

  Future<void> pumpAppBar(WidgetTester tester, {required bool isRestrictedEmail}) async {
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      child: EmailViewAppBarWidget(
        presentationEmail: PresentationEmail(from: {EmailAddress('Alice', 'alice@example.com')}),
        onBackAction: () {},
        isSearchActivated: false,
        emailLoaded: null,
        isRestrictedEmail: isRestrictedEmail,
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('EmailViewAppBarWidget print button', () {
    testWidgets('should not offer Print for a restricted email', (tester) async {
      await pumpAppBar(tester, isRestrictedEmail: true);

      expect(printButton, findsNothing);
    });

    testWidgets('should offer Print for an email that is not restricted', (tester) async {
      await pumpAppBar(tester, isRestrictedEmail: false);

      expect(printButton, findsOneWidget);
    });
  });
}
