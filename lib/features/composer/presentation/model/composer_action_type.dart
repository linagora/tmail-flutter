import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

enum ComposerActionType {
  markAsImportant,
  requestReadReceipt,
  sendAnonymously,
  sendOnBehalf,
  restrictedDistribution,
  saveAsDraft,
  saveAsTemplate,
  delete;

  String getContextMenuTitle(AppLocalizations appLocalizations) {
    switch (this) {
      case ComposerActionType.markAsImportant:
        return appLocalizations.markAsImportant;
      case ComposerActionType.requestReadReceipt:
        return appLocalizations.requestReadReceipt;
      case ComposerActionType.sendAnonymously:
        return appLocalizations.sendAnonymously;
      case ComposerActionType.sendOnBehalf:
        return appLocalizations.sendOnBehalf;
      case ComposerActionType.restrictedDistribution:
        return appLocalizations.restrictedDistribution;
      case ComposerActionType.saveAsDraft:
        return appLocalizations.saveAsDraft;
      case ComposerActionType.saveAsTemplate:
        return appLocalizations.saveAsTemplate;
      case ComposerActionType.delete:
        return appLocalizations.delete;
    }
  }

  String getContextMenuIcon(ImagePaths imagePath) {
    switch (this) {
      case ComposerActionType.markAsImportant:
        return imagePath.icMarkAsImportant;
      case ComposerActionType.requestReadReceipt:
        return imagePath.icReadReceipt;
      case ComposerActionType.sendAnonymously:
        return imagePath.icEyeOff;
      case ComposerActionType.sendOnBehalf:
        return imagePath.icUser;
      case ComposerActionType.restrictedDistribution:
        return imagePath.icLock;
      case ComposerActionType.saveAsDraft:
        return imagePath.icSaveToDraft;
      case ComposerActionType.saveAsTemplate:
        return imagePath.icSaveToDraft;
      case ComposerActionType.delete:
        return imagePath.icDeleteMailbox;
    }
  }

  Color getContextMenuTitleColor() {
    switch (this) {
      case ComposerActionType.delete:
        return AppColor.redFF3347;
      default:
        return Colors.black;
    }
  }

  Color getContextMenuIconColor() {
    switch (this) {
      case ComposerActionType.delete:
        return AppColor.redFF3347;
      default:
        return AppColor.steelGrayA540;
    }
  }

  Key getContextMenuItemKey() {
    switch (this) {
      case ComposerActionType.markAsImportant:
        return const Key('mark_as_important_popup_item');
      case ComposerActionType.requestReadReceipt:
        return const Key('read_receipt_popup_item');
      case ComposerActionType.sendAnonymously:
        return const Key(UiKeys.sendAnonymouslyPopupItem);
      case ComposerActionType.sendOnBehalf:
        return const Key(UiKeys.sendOnBehalfPopupItem);
      case ComposerActionType.restrictedDistribution:
        return const Key(UiKeys.composerRestrictedDistributionItem);
      case ComposerActionType.saveAsDraft:
        return const Key(UiKeys.saveDraftPopupItem);
      case ComposerActionType.saveAsTemplate:
        return const Key(UiKeys.saveTemplatePopupItem);
      case ComposerActionType.delete:
        return const Key('delete_popup_item');
    }
  }

  /// Whether the composer stays open after this action, so the editor
  /// selection/focus should be restored.
  bool get keepsComposerOpen {
    switch (this) {
      case ComposerActionType.markAsImportant:
      case ComposerActionType.requestReadReceipt:
      case ComposerActionType.sendAnonymously:
      case ComposerActionType.sendOnBehalf:
      case ComposerActionType.restrictedDistribution:
        return true;
      case ComposerActionType.saveAsDraft:
      case ComposerActionType.saveAsTemplate:
      case ComposerActionType.delete:
        return false;
    }
  }
}
