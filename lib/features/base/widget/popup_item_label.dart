import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/styles/popup_item_widget_style.dart';

/// The name of a menu item, with an optional second line under it.
class PopupItemLabel extends StatelessWidget {
  final Text name;
  final String? secondaryName;

  const PopupItemLabel({super.key, required this.name, this.secondaryName});

  @override
  Widget build(BuildContext context) {
    final secondary = secondaryName;
    if (secondary == null) return name;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        name,
        Text(
          secondary,
          style: PopupItemWidgetStyle.secondaryTextStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
