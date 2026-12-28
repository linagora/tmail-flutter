import 'package:core/presentation/extensions/color_extension.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:tmail_ui_user/features/base/styles/popup_item_widget_style.dart';
import 'package:tmail_ui_user/features/base/widget/popup_item_label.dart';

class PopupItemWidget extends StatelessWidget {

  final String iconAction;
  final String nameAction;
  final String? secondaryName;
  final bool isNameDimmed;
  final Color? colorIcon;
  final double? iconSize;
  final double? iconSpace;
  final TextStyle? styleName;
  final bool? isSelected;
  final String? selectedIcon;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onCallbackAction;

  const PopupItemWidget({
    Key? key,
    required this.iconAction,
    required this.nameAction,
    this.secondaryName,
    this.isNameDimmed = false,
    this.colorIcon,
    this.iconSize,
    this.styleName,
    this.isSelected,
    this.padding,
    this.iconSpace,
    this.selectedIcon,
    this.onCallbackAction,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final nameStyle = styleName ?? PopupItemWidgetStyle.labelTextStyle;
    return PointerInterceptor(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onCallbackAction,
          child: Container(
            height: secondaryName == null ? PopupItemWidgetStyle.height : null,
            constraints: const BoxConstraints(
              minHeight: PopupItemWidgetStyle.height,
              maxWidth: PopupItemWidgetStyle.maxWidth,
            ),
            padding: padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  iconAction,
                  width: iconSize ?? PopupItemWidgetStyle.iconSize,
                  height: iconSize ?? PopupItemWidgetStyle.iconSize,
                  fit: BoxFit.fill,
                  colorFilter: colorIcon?.asFilter()
                ),
                SizedBox(width: iconSpace ?? PopupItemWidgetStyle.space),
                Expanded(
                  child: PopupItemLabel(
                    name: Text(
                      nameAction,
                      style: isNameDimmed
                          ? nameStyle.copyWith(
                              color: nameStyle.color?.withValues(alpha: PopupItemWidgetStyle.disabledOpacity),
                            )
                          : nameStyle,
                    ),
                    secondaryName: secondaryName,
                  ),
                ),
                if (isSelected == true && selectedIcon != null)
                  Padding(
                    padding: PopupItemWidgetStyle.iconSelectedPadding,
                    child: SvgPicture.asset(
                      selectedIcon!,
                      width: PopupItemWidgetStyle.selectedIconSize,
                      height: PopupItemWidgetStyle.selectedIconSize,
                      fit: BoxFit.fill,
                    ),
                  )
              ],
            ),
          )
        ),
      ),
    );
  }
}
