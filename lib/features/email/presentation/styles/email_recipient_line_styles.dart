import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';

/// Text and spacing of the address lines under the sender in the email view (To, Cc, Bcc, Sent by).
class EmailRecipientLineStyles {
  static const EdgeInsetsGeometry labelPadding = EdgeInsetsDirectional.symmetric(vertical: 4);
  static const EdgeInsetsGeometry addressPadding = EdgeInsetsDirectional.all(4);

  static TextStyle labelTextStyle({required bool isMobileResponsive}) =>
      _lineTextStyle(isMobileResponsive ? AppColor.gray6D7885 : AppColor.gray9AA7B6);

  static TextStyle addressTextStyle({required bool isMobileResponsive}) =>
      _lineTextStyle(isMobileResponsive ? AppColor.gray6D7885 : Colors.black);

  static TextStyle _lineTextStyle(Color color) => ThemeUtils.textStyleInter400.copyWith(
    fontSize: 14,
    height: 1,
    letterSpacing: -0.14,
    color: color,
  );
}
