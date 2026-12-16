import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

typedef RestrictedDistributionOptionWidgetBuilder = Widget Function(bool isRestricted, String? lockReason);

/// Builds the "Restricted distribution" option of a composer, only while it is offered,
/// with why it cannot be turned off while answering a restricted email.
class RestrictedDistributionOptionBuilder extends ConsumerWidget {
  final String? composerId;
  final RestrictedDistributionOptionWidgetBuilder builder;

  const RestrictedDistributionOptionBuilder({
    super.key,
    required this.composerId,
    required this.builder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final option = RestrictedDistribution.composerOption(
      status: ref.watch(restrictedDistributionStatusProvider),
      isRestricted: ref.watch(composerRestrictedDistributionSentProvider(composerId)),
    );
    if (option == null) return const SizedBox.shrink();
    final appLocalizations = AppLocalizations.of(context);
    final isLocked = ref.watch(composerRestrictedDistributionLockedProvider(composerId));
    return LockedRestrictedDistributionOption(
      isLocked: isLocked,
      child: builder(option, isLocked ? appLocalizations.restrictedDistributionRequired : null),
    );
  }
}

/// Shows the option checked but disabled while it is locked, as a disabled menu item.
class LockedRestrictedDistributionOption extends StatelessWidget {
  // The disabled opacity of a Material menu item.
  static const double _disabledOpacity = 0.38;

  final bool isLocked;
  final Widget child;

  const LockedRestrictedDistributionOption({super.key, required this.isLocked, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!isLocked) return child;
    return Semantics(
      enabled: false,
      child: IgnorePointer(child: Opacity(opacity: _disabledOpacity, child: child)),
    );
  }
}

/// Hides [child] while answering a restricted email, for the actions that would
/// leak it, like Print and Save as template.
class HiddenWhenRestrictedDistributionRequired extends ConsumerWidget {
  final String? composerId;
  final Widget child;

  const HiddenWhenRestrictedDistributionRequired({
    super.key,
    required this.composerId,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(composerRestrictedDistributionLockedProvider(composerId))
          ? const SizedBox.shrink()
          : child;
}
