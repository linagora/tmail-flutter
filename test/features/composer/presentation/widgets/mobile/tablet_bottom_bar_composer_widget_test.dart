import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile/tablet_bottom_bar_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/tablet_bottom_bar_composer_widget.dart';

import '../../../../../fixtures/widget_fixtures.dart';

void main() {
  group('Send anonymously button:', _sendAnonymouslyTests);
  group('Send on behalf button:', _sendOnBehalfTests);
}

final _sendAnonymouslyButton = find.byKey(const ValueKey(UiKeys.sendAnonymouslyButton));

/// Whether a composer option is on, and its button's action, absent when the button is not offered.
typedef _Option = ({bool isOn, VoidCallback? toggle});

const _Option _notOffered = (isOn: false, toggle: null);

Future<void> _pumpBottomBar(WidgetTester tester, {_Option anonymously = _notOffered, _Option onBehalf = _notOffered}) async {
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
          isSendingAnonymously: anonymously.isOn,
          toggleSendAnonymouslyAction: anonymously.toggle,
          isSendingOnBehalf: onBehalf.isOn,
          toggleSendOnBehalfAction: onBehalf.toggle,
          composerId: null,
          toggleRestrictedDistributionAction: () {},
        ),
      ),
    ),
    logicalSize: const Size(1024, 768),
  );
}

Color? _sendAnonymouslyIconColor(WidgetTester tester) =>
    tester.widget<TMailButtonWidget>(_sendAnonymouslyButton).iconColor;

void _sendAnonymouslyTests() {
  testWidgets('SHOULD NOT show the button WHEN no team identity is selected', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    await _pumpBottomBar(tester);

    expect(_sendAnonymouslyButton, findsNothing);
  });

  testWidgets('SHOULD toggle sending anonymously once WHEN a team identity is selected and the button is tapped', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    var toggles = 0;
    await _pumpBottomBar(tester, anonymously: (isOn: false, toggle: () => toggles++));

    expect(_sendAnonymouslyIconColor(tester), TabletBottomBarComposerWidgetStyle.iconColor);
    expect(find.byTooltip('Send anonymously'), findsOneWidget);

    await tester.tap(_sendAnonymouslyButton);
    await tester.pump();

    expect(toggles, 1);
  });

  testWidgets('SHOULD show the button as selected WHEN the composer already sends anonymously', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    await _pumpBottomBar(tester, anonymously: (isOn: true, toggle: () {}));

    expect(_sendAnonymouslyIconColor(tester), TabletBottomBarComposerWidgetStyle.selectedIconColor);
    expect(find.byTooltip('Turn off anonymous sending'), findsOneWidget);
  });
}

void _sendOnBehalfTests() {
  final sendOnBehalfButton = find.byKey(const ValueKey(UiKeys.sendOnBehalfButton));

  Color? sendOnBehalfIconColor(WidgetTester tester) => tester.widget<TMailButtonWidget>(sendOnBehalfButton).iconColor;

  testWidgets('SHOULD NOT show the button WHEN the owner does not let me choose', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    await _pumpBottomBar(tester, onBehalf: (isOn: true, toggle: null));

    expect(sendOnBehalfButton, findsNothing);
  });

  testWidgets('SHOULD toggle sending on behalf once WHEN the button is tapped', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    var toggles = 0;
    await _pumpBottomBar(tester, onBehalf: (isOn: false, toggle: () => toggles++));

    expect(sendOnBehalfIconColor(tester), TabletBottomBarComposerWidgetStyle.iconColor);
    expect(find.byTooltip('Send on behalf'), findsOneWidget);

    await tester.tap(sendOnBehalfButton);
    await tester.pump();

    expect(toggles, 1);
  });

  testWidgets('SHOULD show the button as selected WHEN the composer already sends on behalf', (tester) async {
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    await _pumpBottomBar(tester, onBehalf: (isOn: true, toggle: () {}));

    expect(sendOnBehalfIconColor(tester), TabletBottomBarComposerWidgetStyle.selectedIconColor);
  });
}
