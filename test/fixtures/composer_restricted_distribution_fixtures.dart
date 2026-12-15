import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/riverpod_composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

/// Registers the composer restricted distribution flag over [container], by default one whose status is still loading.
ComposerRestrictedDistributionSource putComposerRestrictedDistributionSource([ProviderContainer? container]) {
  // Replaced rather than deleted on teardown: controllers still read it from their onClose.
  Get.delete<ComposerRestrictedDistributionSource>(force: true);
  return Get.put<ComposerRestrictedDistributionSource>(
    RiverpodComposerRestrictedDistributionSource(container ?? _containerWithStatusLoading()),
  );
}

// A fixed unknown status, so no test starts the real label load and its retry timer.
ProviderContainer _containerWithStatusLoading() => ProviderContainer(overrides: [
      restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.unknown),
    ]);
