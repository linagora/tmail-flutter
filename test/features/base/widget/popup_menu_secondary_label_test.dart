import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/styles/popup_item_widget_style.dart';
import 'package:tmail_ui_user/features/base/widget/popup_item_widget.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu/popup_menu_item_action_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/popup_menu_item_composer_type_action.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

void main() {
  const label = 'Restricted distribution';
  const reason = 'Required by the original message';
  final imagePaths = ImagePaths();

  // The web and the phone composer menus show the same option through two widgets.
  final menuItems = <String, Widget Function(String? secondary)>{
    'PopupItemWidget': (secondary) => PopupItemWidget(
          iconAction: imagePaths.icLock,
          nameAction: label,
          secondaryName: secondary,
        ),
    'PopupMenuItemActionWidget': (secondary) => PopupMenuItemActionWidget(
          menuAction: PopupMenuItemComposerTypeAction(
            ComposerActionType.restrictedDistribution,
            const [],
            AppLocalizations(),
            imagePaths,
            restrictedDistributionLockReason: secondary,
          ),
          menuActionClick: (_) {},
        ),
  };

  menuItems.forEach((name, buildItem) {
    group('$name secondary label', () {
      Future<void> pumpItem(WidgetTester tester, String? secondary, {double textScale = 1}) =>
          tester.pumpWidget(MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
              child: Center(child: SizedBox(width: 240, child: buildItem(secondary))),
            ),
          ));

      double itemHeight(WidgetTester tester) => tester.getSize(find.byType(InkWell)).height;

      testWidgets('should keep the plain item at its fixed height WHEN there is none', (tester) async {
        await pumpItem(tester, null, textScale: 2);

        expect(find.text(label), findsOneWidget);
        expect(find.text(reason), findsNothing);
        expect(itemHeight(tester), PopupItemWidgetStyle.height);
      });

      testWidgets('should show it on one line under the name', (tester) async {
        await pumpItem(tester, reason);

        final secondary = tester.widget<Text>(find.text(reason));
        expect(secondary.style, PopupItemWidgetStyle.secondaryTextStyle);
        expect(secondary.maxLines, 1);
        expect(secondary.overflow, TextOverflow.ellipsis);
        expect(tester.getTopLeft(find.text(reason)).dy, tester.getBottomLeft(find.text(label)).dy);
        expect(tester.getTopLeft(find.text(reason)).dx, tester.getTopLeft(find.text(label)).dx);
      });

      testWidgets('should grow instead of overflowing WHEN the text is large', (tester) async {
        await pumpItem(tester, reason, textScale: 2);

        expect(tester.takeException(), isNull);
        expect(itemHeight(tester), greaterThan(PopupItemWidgetStyle.height));
      });
    });
  });
}
