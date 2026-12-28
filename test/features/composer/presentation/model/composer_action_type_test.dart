import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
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
  });
}
