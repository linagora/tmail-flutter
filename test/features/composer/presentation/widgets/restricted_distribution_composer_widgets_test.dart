import 'package:core/presentation/extensions/composer_attachment_extension_registry.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:custom_pop_up_menu/custom_pop_up_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu_overlay_widget.dart';
import 'package:tmail_ui_user/features/base/widget/popup_item_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_attachment_extension_registry_provider.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/tablet_bottom_bar_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_tag_item_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/restricted_distribution_option_builder.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/restricted_distribution_subject_icon.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/subject_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/bottom_bar_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/more_options_menu_composer_widget.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../../../../fixtures/widget_fixtures.dart';

const _composerId = 'composer-1';
const _optionKey = Key(UiKeys.composerRestrictedDistributionItem);

void main() {
  late ProviderContainer container;
  late CustomPopupMenuController menuController;
  late int toggleCount;
  late List<String> actions;

  ProviderContainer createContainer({
    required RestrictedDistributionStatus status,
    bool isRestricted = false,
    bool isRequired = false,
  }) {
    final created = ProviderContainer(
      overrides: [
        restrictedDistributionStatusProvider.overrideWithValue(status),
        composerAttachmentExtensionRegistryProvider.overrideWith(
          (ref) => const ComposerAttachmentExtensionRegistry([]),
        ),
      ],
    );
    created.read(composerRestrictedDistributionProvider(_composerId).notifier).set(isRestricted);
    created.read(composerRestrictedDistributionRequiredProvider(_composerId).notifier).set(isRequired);
    return created;
  }

  setUp(() {
    toggleCount = 0;
    actions = [];
    menuController = CustomPopupMenuController();
    container = createContainer(status: RestrictedDistributionStatus.off);
  });

  tearDown(() {
    container.dispose();
    menuController.dispose();
  });

  void useContainer({
    required RestrictedDistributionStatus status,
    bool isRestricted = false,
    bool isRequired = false,
  }) {
    container.dispose();
    container = createContainer(status: status, isRestricted: isRestricted, isRequired: isRequired);
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: container,
      child: Scaffold(body: child),
    ));
    await tester.pumpAndSettle();
  }

  void enablePrint() {
    PlatformInfo.isTestingForWeb = true;
    PlatformInfo.isTestingForCanvasKit = true;
    addTearDown(() {
      PlatformInfo.isTestingForWeb = false;
      PlatformInfo.isTestingForCanvasKit = false;
    });
  }

  testWidgets('should offer the hidden actions again WHEN the account lacks the dr label', (tester) async {
    useContainer(status: RestrictedDistributionStatus.off, isRestricted: true, isRequired: true);

    await pump(tester, const HiddenWhenRestrictedDistributionRequired(composerId: _composerId, child: Text('Print')));

    expect(find.text('Print'), findsOneWidget);
  });

  testWidgets('should not let a recipient be edited WHEN recipients cannot be added', (tester) async {
    Get.put(ResponsiveUtils());
    addTearDown(Get.reset);

    await pump(tester, RecipientComposerWidget(
      prefix: PrefixEmailAddress.to,
      listEmailAddress: [EmailAddress('test1', 'test1@example.com')],
      imagePaths: ImagePaths(),
      maxWidth: 360,
      canAddRecipients: false,
    ));

    expect(tester.widget<RecipientTagItemWidget>(find.byType(RecipientTagItemWidget)).canEditRecipient, isFalse);
  });

  group('RestrictedDistributionSubjectIcon', () {
    testWidgets('should not show the icon while the option is off', (tester) async {
      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsNothing);
    });

    testWidgets('should show the lock icon while the option is on', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsOneWidget);
      expect(find.byTooltip('Restricted distribution'), findsOneWidget);
      expect(find.text('Restricted distribution'), findsNothing);
    });

    testWidgets('should not show the icon WHEN the account lacks the dr label', (tester) async {
      useContainer(status: RestrictedDistributionStatus.off, isRestricted: true);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsNothing);
    });

    testWidgets('should show the icon WHILE the status loads or after a failed load, as the email is still sent restricted', (tester) async {
      useContainer(status: RestrictedDistributionStatus.unknown, isRestricted: true);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsOneWidget);
    });

    testWidgets('should not show the icon WHILE the status loads and the option is off', (tester) async {
      useContainer(status: RestrictedDistributionStatus.unknown);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsNothing);
    });

    testWidgets('should tell the restriction is required WHEN answering a restricted email', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byTooltip('Restricted distribution · required by the original message'), findsOneWidget);
      expect(find.byTooltip('Restricted distribution'), findsNothing);
    });

    testWidgets('should follow the flag of its own composer only', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on);
      container.read(composerRestrictedDistributionProvider('other').notifier).set(true);

      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      expect(find.byKey(const Key(UiKeys.composerRestrictedDistributionIcon)), findsNothing);
    });
  });

  group('SubjectComposerWidget with the icon', () {
    Future<double> subjectFieldWidth(WidgetTester tester, {Widget? leading}) async {
      final textController = TextEditingController();
      addTearDown(textController.dispose);
      await pump(
        tester,
        SubjectComposerWidget(
          focusNode: null,
          textController: textController,
          onTextChange: null,
          leading: leading,
        ),
      );
      return tester.getSize(find.byType(TextField)).width;
    }

    testWidgets('should give the subject the whole row WHEN the option is off', (tester) async {
      final widthWithoutIcon = await subjectFieldWidth(tester);

      final widthWithHiddenIcon = await subjectFieldWidth(
        tester,
        leading: RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()),
      );

      expect(find.byKey(const ValueKey(UiKeys.composerRestrictedDistributionIcon)), findsNothing);
      expect(widthWithHiddenIcon, widthWithoutIcon);
    });

    testWidgets('should place the icon before the subject', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);

      await subjectFieldWidth(
        tester,
        leading: RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()),
      );

      final icon = find.byKey(const ValueKey(UiKeys.composerRestrictedDistributionIcon));
      expect(tester.getTopRight(icon).dx, tester.getTopLeft(find.byType(TextField)).dx);
    });

    testWidgets('should tell the restriction WHEN the icon is tapped', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);
      await pump(tester, RestrictedDistributionSubjectIcon(composerId: _composerId, imagePaths: ImagePaths()));

      await tester.tap(find.byTooltip('Restricted distribution'));
      await tester.pumpAndSettle();

      expect(find.text('Restricted distribution'), findsOneWidget);
    });
  });

  group('BottomBarComposerWidget', () {
    Widget bar({bool isEmailChanged = false}) => BottomBarComposerWidget(
      composerId: _composerId,
      imagePaths: ImagePaths(),
      isCodeViewEnabled: false,
      isEmailChanged: isEmailChanged,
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
      printDraftAction: () => actions.add('print'),
      toggleMarkAsImportantAction: () {},
      toggleRestrictedDistributionAction: () => toggleCount++,
      saveAsTemplateAction: () => actions.add('template'),
      onOpenInsertLink: () {},
    );

    Future<void> openMoreMenu(WidgetTester tester, {bool isEmailChanged = false}) async {
      await pump(tester, bar(isEmailChanged: isEmailChanged));
      await tester.tap(find.byType(PopupMenuOverlayWidget));
      await tester.pumpAndSettle();
    }

    testWidgets('should not offer the option without the feature', (tester) async {
      await openMoreMenu(tester);

      expect(find.byKey(const Key(UiKeys.saveTemplatePopupItem)), findsOneWidget);
      expect(find.byKey(_optionKey), findsNothing);
    });

    testWidgets('should offer the option unchecked and toggle it on tap', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on);
      await openMoreMenu(tester);

      expect(tester.widget<PopupItemWidget>(find.byKey(_optionKey)).isSelected, isFalse);

      await tester.tap(find.byKey(_optionKey));
      await tester.pumpAndSettle();

      expect(toggleCount, 1);
      expect(find.byKey(_optionKey), findsNothing);
    });

    testWidgets('should show the option checked while it is on', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);
      await openMoreMenu(tester);

      expect(tester.widget<PopupItemWidget>(find.byKey(_optionKey)).isSelected, isTrue);
    });

    testWidgets('should not offer the option WHEN a restricted draft opens on an account without the dr label', (tester) async {
      useContainer(status: RestrictedDistributionStatus.off, isRestricted: true);
      await openMoreMenu(tester);

      expect(find.byKey(_optionKey), findsNothing);
    });

    testWidgets('should show the option checked with its reason and no template WHEN it is required', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);
      await openMoreMenu(tester);

      final option = tester.widget<PopupItemWidget>(find.byKey(_optionKey));
      expect(option.isSelected, isTrue);
      expect(option.nameAction, 'Restricted distribution');
      expect(option.secondaryName, 'Required by the original message');
      expect(find.text('Required by the original message'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Restricted distribution').last).style?.color, Colors.black.withValues(alpha: 0.38));
      expect(find.ancestor(of: find.byKey(_optionKey), matching: find.byType(Opacity)), findsNothing);
      expect(find.byKey(const Key(UiKeys.saveTemplatePopupItem)), findsNothing);
    });

    testWidgets('should not toggle the option WHEN it is required', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);
      await openMoreMenu(tester);

      await tester.tap(find.byKey(_optionKey), warnIfMissed: false);
      await tester.pump();

      expect(toggleCount, 0);
      expect(tester.getSemantics(find.byKey(_optionKey)), isSemantics(isEnabled: false, hasEnabledState: true));
    });

    testWidgets('should print and save as template WHEN the restriction is not required', (tester) async {
      enablePrint();
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);
      await openMoreMenu(tester, isEmailChanged: true);
      await tester.tap(find.text('Print'));
      await tester.pumpAndSettle();
      await openMoreMenu(tester, isEmailChanged: true);
      await tester.tap(find.byKey(const Key(UiKeys.saveTemplatePopupItem)));
      await tester.pumpAndSettle();

      expect(actions, ['print', 'template']);
    });

    testWidgets('should offer neither print nor template WHEN the restriction is required', (tester) async {
      enablePrint();
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);
      await openMoreMenu(tester, isEmailChanged: true);

      expect(find.byKey(_optionKey), findsOneWidget);
      expect(find.text('Print'), findsNothing);
      expect(find.byKey(const Key(UiKeys.saveTemplatePopupItem)), findsNothing);
    });
  });

  group('MoreOptionsMenuComposerWidget', () {
    Future<void> openMenu(WidgetTester tester) async {
      await pump(tester, MoreOptionsMenuComposerWidget(
        imagePaths: ImagePaths(),
        menuController: menuController,
        overflowMenuItems: const [],
        isCodeViewEnabled: false,
        hasRequestReadReceipt: false,
        isMarkAsImportant: false,
        isEmailChanged: true,
        toggleCodeViewAction: () {},
        toggleRequestReadReceiptAction: () {},
        printDraftAction: () => actions.add('print'),
        saveToDraftsAction: () {},
        saveToTemplateAction: () => actions.add('template'),
        deleteComposerAction: () {},
        toggleMarkAsImportantAction: () {},
        composerId: _composerId,
        toggleRestrictedDistributionAction: () => toggleCount++,
      ));
      await tester.tap(find.byKey(const Key(UiKeys.composerMoreButton)));
      await tester.pumpAndSettle();
    }

    testWidgets('should print and save as template WHEN the restriction is not required', (tester) async {
      enablePrint();
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true);
      await openMenu(tester);
      await tester.tap(find.text('Print'));
      await tester.pumpAndSettle();
      await openMenu(tester);
      await tester.tap(find.byKey(const Key(UiKeys.saveTemplatePopupItem)));
      await tester.pumpAndSettle();

      expect(actions, ['print', 'template']);
    });

    testWidgets('should tell why the option stays on and offer neither print nor template WHEN the restriction is required', (tester) async {
      enablePrint();
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);
      await openMenu(tester);

      expect(tester.widget<PopupItemWidget>(find.byKey(_optionKey)).secondaryName, 'Required by the original message');
      expect(find.text('Print'), findsNothing);
      expect(find.byKey(const Key(UiKeys.saveTemplatePopupItem)), findsNothing);
    });
  });

  group('TabletBottomBarComposerWidget', () {
    Widget bar() => TabletBottomBarComposerWidget(
      imagePaths: ImagePaths(),
      hasReadReceipt: false,
      isMarkAsImportant: false,
      deleteComposerAction: () {},
      saveToDraftAction: () {},
      sendMessageAction: () {},
      requestReadReceiptAction: () {},
      toggleMarkAsImportantAction: () {},
      composerId: _composerId,
      toggleRestrictedDistributionAction: () => toggleCount++,
    );

    testWidgets('should not offer the option without the feature', (tester) async {
      await pump(tester, bar());

      expect(find.byKey(_optionKey), findsNothing);
    });

    testWidgets('should offer the option and toggle it on tap', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on);
      await pump(tester, bar());

      await tester.tap(find.byKey(_optionKey));

      expect(toggleCount, 1);
      expect(find.byTooltip('Restricted distribution'), findsOneWidget);
    });

    testWidgets('should keep the option while it is on', (tester) async {
      useContainer(status: RestrictedDistributionStatus.unknown, isRestricted: true);
      await pump(tester, bar());

      expect(find.byKey(_optionKey), findsOneWidget);
    });

    testWidgets('should tell why the option stays on WHEN it is required', (tester) async {
      useContainer(status: RestrictedDistributionStatus.on, isRestricted: true, isRequired: true);
      await pump(tester, bar());

      expect(find.byTooltip('Restricted distribution · required by the original message'), findsOneWidget);
    });
  });
}
