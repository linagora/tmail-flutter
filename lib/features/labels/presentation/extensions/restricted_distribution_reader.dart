import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

extension RestrictedDistributionWatcher on WidgetRef {
  bool watchIsRestrictedEmail(PresentationEmail? email) =>
      RestrictedDistribution.isRestrictedEmail(
        email?.keywords,
        watch(restrictedDistributionStatusProvider),
      );
}

/// For a GetX reader: without a context the status is unknown, so it fails closed.
bool readIsRestrictedEmail(BuildContext? context, PresentationEmail? email) {
  final status = context == null
      ? RestrictedDistributionStatus.unknown
      : ProviderScope.containerOf(context, listen: false).read(restrictedDistributionStatusProvider);
  return RestrictedDistribution.isRestrictedEmail(email?.keywords, status);
}
