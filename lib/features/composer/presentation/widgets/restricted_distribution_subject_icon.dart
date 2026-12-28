import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Before the subject, so the author sees the restriction with every menu closed.
class RestrictedDistributionSubjectIcon extends ConsumerWidget {
  static const Color _fillColor = Color(0x14FF8F00);
  static const Color _tooltipColor = Color(0xFF2C3039);

  final String? composerId;
  final ImagePaths imagePaths;

  const RestrictedDistributionSubjectIcon({
    super.key,
    required this.composerId,
    required this.imagePaths,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Shown whenever the email is sent restricted, also while the labels load or fail to load.
    if (!ref.watch(composerRestrictedDistributionSentProvider(composerId))) {
      return const SizedBox.shrink();
    }
    final appLocalizations = AppLocalizations.of(context);
    final label = ref.watch(composerRestrictedDistributionRequiredProvider(composerId))
        ? appLocalizations.restrictedDistributionRequiredTooltip
        : appLocalizations.restrictedDistribution;
    return Padding(
      key: const ValueKey(UiKeys.composerRestrictedDistributionIcon),
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Semantics(
        label: label,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          // A tap shows it on a touch screen, which has no hover.
          triggerMode: TooltipTriggerMode.tap,
          preferBelow: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            color: _tooltipColor,
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
          textStyle: ThemeUtils.defaultTextStyleInterFont.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            color: Colors.white,
          ),
          child: Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: _fillColor, shape: BoxShape.circle),
            child: SvgPicture.asset(
              imagePaths.icLock,
              width: 12,
              height: 12,
              colorFilter: AppColor.textSecondary.asFilter(),
            ),
          ),
        ),
      ),
    );
  }
}
