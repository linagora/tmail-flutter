import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/widget/default_switch_icon_widget.dart';

class SwitchLabelButtonWidget extends StatelessWidget {
  final ImagePaths imagePaths;
  final bool isActive;
  final String label;
  final VoidCallback? onSwitchAction;
  final EdgeInsetsGeometry? padding;

  /// Label then switch, as wide as they are, to sit inline in a row.
  final bool isLabelFirst;

  const SwitchLabelButtonWidget({
    super.key,
    required this.imagePaths,
    required this.isActive,
    required this.label,
    required this.onSwitchAction,
    this.padding,
    this.isLabelFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    final switchButton = InkWell(
      onTap: onSwitchAction,
      child: DefaultSwitchIconWidget(
        imagePaths: imagePaths,
        isEnabled: isActive,
      ),
    );
    final labelStyle = ThemeUtils.textStyleBodyBody2(color: Colors.black);
    final bodyWidget = isLabelFirst
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A long translation or large text wraps instead of overflowing the row.
              Flexible(child: Text(label, style: labelStyle)),
              const SizedBox(width: 8),
              switchButton,
            ],
          )
        : Row(
            children: [
              switchButton,
              const SizedBox(width: 16),
              Expanded(child: Text(label, style: labelStyle)),
            ],
          );

    if (padding != null) {
      return Padding(padding: padding!, child: bodyWidget);
    } else {
      return bodyWidget;
    }
  }
}
