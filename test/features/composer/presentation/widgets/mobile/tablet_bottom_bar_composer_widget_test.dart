import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile/tablet_bottom_bar_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/tablet_bottom_bar_composer_widget.dart';

import '../../../../../fixtures/widget_fixtures.dart';

void main() {
  final sendAnonymouslyButton = find.byKey(const ValueKey(UiKeys.sendAnonymouslyButton));

  Future<void> pumpBottomBar(
    WidgetTester tester, {
    bool isSendingAnonymously = false,
    VoidCallback? toggleSendAnonymouslyAction,
  }) async {
    await WidgetFixtures.pumpResponsiveWidget(
      tester,
      WidgetFixtures.makeTestableWidget(
        child: Scaffold(
          body: TabletBottomBarComposerWidget(
            imagePaths: ImagePaths(),
            hasReadReceipt: false,
            isMarkAsImportant: false,
            deleteComposerAction: () {},
            saveToDraftAction: () {},
            sendMessageAction: () {},
            requestReadReceiptAction: () {},
            toggleMarkAsImportantAction: () {},
            isSendingAnonymously: isSendingAnonymously,
            toggleSendAnonymouslyAction: toggleSendAnonymouslyAction,
            composerId: null,
            toggleRestrictedDistributionAction: () {},
          ),
        ),
      ),
      logicalSize: const Size(1024, 768),
    );
  }

  Color? sendAnonymouslyIconColor(WidgetTester tester) =>
      tester.widget<TMailButtonWidget>(sendAnonymouslyButton).iconColor;

  group('Send anonymously button:', () {
    testWidgets('SHOULD NOT show the button WHEN no team identity is selected', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await pumpBottomBar(tester);

      expect(sendAnonymouslyButton, findsNothing);
    });

    testWidgets('SHOULD toggle sending anonymously once WHEN a team identity is selected and the button is tapped', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      var toggles = 0;
      await pumpBottomBar(tester, toggleSendAnonymouslyAction: () => toggles++);

      expect(sendAnonymouslyIconColor(tester), TabletBottomBarComposerWidgetStyle.iconColor);
      expect(find.byTooltip('Send anonymously'), findsOneWidget);

      await tester.tap(sendAnonymouslyButton);
      await tester.pump();

      expect(toggles, 1);
    });

    testWidgets('SHOULD show the button as selected WHEN the composer already sends anonymously', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await pumpBottomBar(tester, isSendingAnonymously: true, toggleSendAnonymouslyAction: () {});

      expect(sendAnonymouslyIconColor(tester), TabletBottomBarComposerWidgetStyle.selectedIconColor);
      expect(find.byTooltip('Turn off anonymous sending'), findsOneWidget);
    });
  });
}
