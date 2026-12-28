import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/popup_menu_item_action.dart';
import 'package:tmail_ui_user/features/base/styles/popup_item_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class PopupMenuItemComposerTypeAction
    extends PopupMenuItemActionRequiredIconWithMultipleSelected<
        ComposerActionType> {
  final AppLocalizations appLocalizations;
  final ImagePaths imagePaths;
  final String? restrictedDistributionLockReason;

  PopupMenuItemComposerTypeAction(
    super.action,
    super.selectedActions,
    this.appLocalizations,
    this.imagePaths, {
    this.restrictedDistributionLockReason,
  });

  @override
  String? get actionSecondaryName =>
      action == ComposerActionType.restrictedDistribution ? restrictedDistributionLockReason : null;

  @override
  String get actionIcon => action.getContextMenuIcon(imagePaths);

  @override
  String get actionName => action.getContextMenuTitle(appLocalizations);

  @override
  Color get actionIconColor => action.getContextMenuIconColor();

  @override
  Color get actionNameColor {
    final color = action.getContextMenuTitleColor();
    return actionSecondaryName == null
        ? color
        : color.withValues(alpha: PopupItemWidgetStyle.disabledOpacity);
  }

  @override
  String get selectedIcon => imagePaths.icFilterSelected;
}
