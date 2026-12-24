import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

typedef RestrictedDistributionOptionWidgetBuilder = Widget Function(bool isRestricted);

/// Builds the "Restricted distribution" option of a composer, only while it is offered.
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
    return option == null ? const SizedBox.shrink() : builder(option);
  }
}
