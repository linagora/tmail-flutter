import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';

class PopupItemWidgetStyle {
  // The disabled opacity of a Material menu item.
  static const double disabledOpacity = 0.38;
  static const double iconSize = 20;
  static const double selectedIconSize = 16;
  static const double space = 16;
  static const double height = 48;
  static const double maxWidth = 300;

  static const EdgeInsetsGeometry iconSelectedPadding =
    EdgeInsetsDirectional.only(start: 16);

  static final TextStyle secondaryTextStyle = ThemeUtils.textStyleBodyBody3(
    color: AppColor.steelGray400,
  ).copyWith(fontSize: 12, height: 16 / 12);

  static final TextStyle labelTextStyle = ThemeUtils.textStyleBodyBody3(
    color: Colors.black,
  );
}