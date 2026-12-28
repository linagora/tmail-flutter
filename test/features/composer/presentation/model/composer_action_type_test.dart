import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu/popup_menu_item_action_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/popup_menu_item_composer_type_action.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

void main() {
  group('ComposerActionType::keepsComposerOpen', () {
    test('is true for actions that leave the composer open', () {
      expect(ComposerActionType.markAsImportant.keepsComposerOpen, isTrue);
      expect(ComposerActionType.requestReadReceipt.keepsComposerOpen, isTrue);
      expect(ComposerActionType.sendAnonymously.keepsComposerOpen, isTrue);
      expect(ComposerActionType.sendOnBehalf.keepsComposerOpen, isTrue);
      expect(ComposerActionType.restrictedDistribution.keepsComposerOpen, isTrue);
    });

    test('is false for actions that close or leave the composer', () {
      expect(ComposerActionType.saveAsDraft.keepsComposerOpen, isFalse);
      expect(ComposerActionType.saveAsTemplate.keepsComposerOpen, isFalse);
      expect(ComposerActionType.delete.keepsComposerOpen, isFalse);
    });
  });

  group('ComposerActionType.restrictedDistribution', () {
    test('shows the lock option under its own key', () {
      const actionType = ComposerActionType.restrictedDistribution;

      expect(actionType.getContextMenuTitle(AppLocalizations()), 'Restricted distribution');
      expect(actionType.getContextMenuIcon(ImagePaths()), ImagePaths().icLock);
      expect(actionType.getContextMenuItemKey(), const Key(UiKeys.composerRestrictedDistributionItem));
    });

    testWidgets('shows why it is locked on a second line of the phone menu', (tester) async {
      Future<void> pump(ComposerActionType actionType, String? reason) => tester.pumpWidget(MaterialApp(
            home: PopupMenuItemActionWidget(
              menuAction: PopupMenuItemComposerTypeAction(
                actionType,
                const [],
                AppLocalizations(),
                ImagePaths(),
                restrictedDistributionLockReason: reason,
              ),
              menuActionClick: (_) {},
            ),
          ));

      await pump(ComposerActionType.restrictedDistribution, 'Required by the original message');
      expect(find.text('Restricted distribution'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Restricted distribution')).style?.color,
        Colors.black.withValues(alpha: 0.38),
      );
      expect(find.text('Required by the original message'), findsOneWidget);

      await pump(ComposerActionType.restrictedDistribution, null);
      expect(find.text('Required by the original message'), findsNothing);

      await pump(ComposerActionType.markAsImportant, 'Required by the original message');
      expect(find.text('Required by the original message'), findsNothing);
    });
  });
}
