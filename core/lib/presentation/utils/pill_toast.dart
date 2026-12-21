import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:core/presentation/views/toast/toast_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// A message toast with one outlined pill action, e.g. "Organize".
class PillToastContent {
  final String message;
  final String pillLabel;
  final VoidCallback onPillClick;
  final Color backgroundColor;
  final String leadingSvgIcon;
  final Duration duration;
  final Color pillBorderColor;

  const PillToastContent({
    required this.message,
    required this.pillLabel,
    required this.onPillClick,
    required this.backgroundColor,
    required this.leadingSvgIcon,
    // Long enough to read the message and reach the pill.
    this.duration = const Duration(seconds: 8),
    this.pillBorderColor = const Color(0xFFB9F6CA),
  });
}

void showPillToast(BuildContext context, PillToastContent content) {
  TMailToast.showToast(
    content.message,
    context,
    maxWidth: Get.find<ResponsiveUtils>().getMaxWidthToast(context),
    toastPosition: ToastPosition.BOTTOM,
    textStyle: ThemeUtils.defaultTextStyleInterFont.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.normal,
      color: Colors.white,
    ),
    backgroundColor: content.backgroundColor,
    trailing: PointerInterceptor(child: _Pill(content)),
    leading: PointerInterceptor(
      child: SvgPicture.asset(
        content.leadingSvgIcon,
        width: 24,
        height: 24,
        fit: BoxFit.fill,
        colorFilter: Colors.white.asFilter(),
      ),
    ),
    toastDuration: content.duration,
  );
}

class _Pill extends StatelessWidget {
  final PillToastContent content;

  const _Pill(this.content);

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: () {
          ToastView.dismiss();
          content.onPillClick();
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: content.pillBorderColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        child: Text(content.pillLabel),
      );
}
