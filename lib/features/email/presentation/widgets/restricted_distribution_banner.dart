import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class RestrictedDistributionBanner extends ConsumerWidget {
  static const Color _lightInk = Color(0xFF1D212A);
  static const double _fillOpacity = 0.05;
  // The lock fills two thirds of its asset, so it is drawn 12 wide.
  static const double _iconSize = 18;

  final PresentationEmail? presentationEmail;
  final ImagePaths imagePaths;
  final bool isMobileResponsive;

  const RestrictedDistributionBanner({
    super.key,
    required this.presentationEmail,
    required this.imagePaths,
    this.isMobileResponsive = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Said only once the account is known to have the feature, unlike the fail-closed action guards.
    final isOn = ref.watch(restrictedDistributionStatusProvider) == RestrictedDistributionStatus.on;
    if (!isOn || !RestrictedDistribution.hasRestrictedKeyword(presentationEmail?.keywords)) {
      return const SizedBox.shrink();
    }

    final appLocalizations = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const ValueKey(UiKeys.restrictedDistributionBanner),
      width: double.infinity,
      margin: isMobileResponsive
          ? const EdgeInsetsDirectional.only(start: 12, end: 12, top: 12)
          : const EdgeInsetsDirectional.only(start: 16, end: 16, top: 16),
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: isMobileResponsive ? 12 : 32),
      color: (isDark ? Colors.white : _lightInk).withValues(alpha: _fillOpacity),
      child: Row(
        children: [
          SizedBox(
            width: isMobileResponsive ? _iconSize : 32,
            child: Center(
              child: SvgPicture.asset(
                imagePaths.icLock,
                width: _iconSize,
                height: _iconSize,
                colorFilter: (isDark ? Colors.white : AppColor.textSecondary).asFilter(),
              ),
            ),
          ),
          SizedBox(width: isMobileResponsive ? 12 : 16),
          Expanded(
            child: Text(
              '${appLocalizations.restrictedDistribution}. ${appLocalizations.restrictedDistributionBannerMessage}',
              style: ThemeUtils.textStyleInter500().copyWith(
                fontSize: 14,
                height: 20 / 14,
                letterSpacing: 0,
                color: (isDark ? Colors.white : AppColor.textPrimary).withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
