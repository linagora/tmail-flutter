import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

/// Next to the subject, so the author sees the restriction with every menu closed.
class RestrictedDistributionComposerChip extends ConsumerWidget {
  final String? composerId;

  const RestrictedDistributionComposerChip({super.key, required this.composerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Shown whenever the email is sent restricted, also while the labels load or fail to load.
    if (!ref.watch(composerRestrictedDistributionSentProvider(composerId))) {
      return const SizedBox.shrink();
    }
    final isRequired = ref.watch(composerRestrictedDistributionRequiredProvider(composerId));
    final appLocalizations = AppLocalizations.of(context);
    final style = LinagoraStatusBadgeStyle.material();
    return Row(
      key: const ValueKey(UiKeys.composerRestrictedDistributionChip),
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_outline, size: 16, color: style.textStyle.color),
        const SizedBox(width: 4),
        Flexible(
          child: LinagoraStatusBadge(
            label: isRequired
                ? appLocalizations.restrictedDistributionChipRequired
                : appLocalizations.restrictedDistribution,
            style: style,
          ),
        ),
      ],
    );
  }
}
