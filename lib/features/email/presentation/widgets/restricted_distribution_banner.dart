import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

class RestrictedDistributionBanner extends ConsumerWidget {
  // The info accent of the design system, light and dark, as the React client shows this banner.
  static const Color _lightAccent = Color(0xFF00BFA5);
  static const Color _darkAccent = Color(0xFF4EE2E5);
  // The fill opacity of a standard info alert, doubled on a dark surface to stay visible.
  static const double _lightFillOpacity = 0.12;
  static const double _darkFillOpacity = 0.24;

  final PresentationEmail? presentationEmail;

  const RestrictedDistributionBanner({super.key, required this.presentationEmail});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Said only once the account is known to have the feature, unlike the fail-closed action guards.
    final isOn = ref.watch(restrictedDistributionStatusProvider) == RestrictedDistributionStatus.on;
    if (!isOn || !RestrictedDistribution.hasRestrictedKeyword(presentationEmail?.keywords)) {
      return const SizedBox.shrink();
    }

    final appLocalizations = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? _darkAccent : _lightAccent;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8, horizontal: 16),
      child: LinagoraAlert(
        key: const ValueKey(UiKeys.restrictedDistributionBanner),
        title: appLocalizations.restrictedDistribution,
        message: appLocalizations.restrictedDistributionBannerMessage,
        variant: LinagoraAlertVariant.filled,
        accentColor: accent,
        backgroundColor: accent.withValues(alpha: isDark ? _darkFillOpacity : _lightFillOpacity),
        size: LinagoraAlertSize.compact,
      ),
    );
  }
}
