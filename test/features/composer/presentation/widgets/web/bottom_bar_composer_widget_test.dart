import 'package:core/presentation/extensions/composer_attachment_extension_registry.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:custom_pop_up_menu/custom_pop_up_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_item_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_attachment_extension_registry_provider.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/bottom_bar_composer_widget.dart';

import '../../../../../fixtures/widget_fixtures.dart';

void main() {
  late ProviderContainer container;
  late CustomPopupMenuController menuController;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        composerAttachmentExtensionRegistryProvider.overrideWith(
          (ref) => const ComposerAttachmentExtensionRegistry([]),
        ),
      ],
    );
    menuController = CustomPopupMenuController();
  });

  tearDown(() {
    container.dispose();
    menuController.dispose();
  });

  Future<void> openMoreMenu(
    WidgetTester tester, {
    bool isSendingAnonymously = false,
    VoidCallback? toggleSendAnonymouslyAction,
    bool isSendingOnBehalf = false,
    VoidCallback? toggleSendOnBehalfAction,
  }) async {
    await WidgetFixtures.pumpResponsiveWidget(
      tester,
      WidgetFixtures.makeTestableWidget(
        providerContainer: container,
        child: BottomBarComposerWidget(
          composerId: 'composer-1',
          imagePaths: ImagePaths(),
          isCodeViewEnabled: false,
          isEmailChanged: false,
          isFormattingOptionsEnabled: false,
          hasReadReceipt: false,
          isMarkAsImportant: false,
          menuMoreOptionController: menuController,
          openRichToolbarAction: () {},
          attachFileAction: () {},
          insertImageAction: () {},
          deleteComposerAction: () {},
          saveToDraftAction: () {},
          sendMessageAction: () {},
          toggleCodeViewAction: () {},
          toggleRequestReadReceiptAction: () {},
          printDraftAction: () {},
          toggleMarkAsImportantAction: () {},
          saveAsTemplateAction: () {},
          onOpenInsertLink: () {},
          isSendingAnonymously: isSendingAnonymously,
          toggleSendAnonymouslyAction: toggleSendAnonymouslyAction,
          isSendingOnBehalf: isSendingOnBehalf,
          toggleSendOnBehalfAction: toggleSendOnBehalfAction,
          toggleRestrictedDistributionAction: () {},
        ),
      ),
      logicalSize: const Size(1280, 800),
    );
    await tester.tap(find.byKey(const Key(UiKeys.composerMoreButton)));
    await tester.pumpAndSettle();
  }

  PopupItemWidget sendAnonymouslyItem(WidgetTester tester) =>
      tester.widget<PopupItemWidget>(find.byKey(const Key(UiKeys.sendAnonymouslyPopupItem)));

  group('Send anonymously item:', () {
    testWidgets('SHOULD NOT list the item WHEN no team identity is selected', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await openMoreMenu(tester);

      expect(find.byType(PopupItemWidget), findsWidgets);
      expect(find.byKey(const Key(UiKeys.sendAnonymouslyPopupItem)), findsNothing);
    });

    testWidgets('SHOULD toggle sending anonymously once WHEN a team identity is selected and the item is tapped', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      var toggles = 0;
      await openMoreMenu(tester, toggleSendAnonymouslyAction: () => toggles++);

      expect(sendAnonymouslyItem(tester).isSelected, isFalse);

      await tester.tap(find.byKey(const Key(UiKeys.sendAnonymouslyPopupItem)));
      await tester.pumpAndSettle();

      expect(toggles, 1);
    });

    testWidgets('SHOULD mark the item as selected WHEN the composer already sends anonymously', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await openMoreMenu(tester, isSendingAnonymously: true, toggleSendAnonymouslyAction: () {});

      expect(sendAnonymouslyItem(tester).isSelected, isTrue);
    });
  });

  group('Send on behalf item:', () {
    const sendOnBehalfKey = Key(UiKeys.sendOnBehalfPopupItem);

    PopupItemWidget sendOnBehalfItem(WidgetTester tester) => tester.widget<PopupItemWidget>(find.byKey(sendOnBehalfKey));

    testWidgets('SHOULD NOT list the item WHEN the owner does not let me choose', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await openMoreMenu(tester, isSendingOnBehalf: true);

      expect(find.byType(PopupItemWidget), findsWidgets);
      expect(find.byKey(sendOnBehalfKey), findsNothing);
    });

    testWidgets('SHOULD toggle sending on behalf once WHEN the item is tapped', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      var toggles = 0;
      await openMoreMenu(tester, toggleSendOnBehalfAction: () => toggles++);

      expect(sendOnBehalfItem(tester).isSelected, isFalse);
      expect(find.descendant(of: find.byKey(sendOnBehalfKey), matching: find.text('Send on behalf')), findsOneWidget);

      await tester.tap(find.byKey(sendOnBehalfKey));
      await tester.pumpAndSettle();

      expect(toggles, 1);
    });

    testWidgets('SHOULD mark the item as selected WHEN the composer already sends on behalf', (tester) async {
      addTearDown(() => WidgetFixtures.resetResponsive(tester));
      await openMoreMenu(tester, isSendingOnBehalf: true, toggleSendOnBehalfAction: () {});

      expect(sendOnBehalfItem(tester).isSelected, isTrue);
    });
  });
}
