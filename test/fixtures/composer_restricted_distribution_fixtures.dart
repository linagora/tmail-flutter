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

/// A status a test changes after the composer opened, through [ChangingRestrictedDistributionStatus.set].
final changingRestrictedDistributionStatusProvider =
    NotifierProvider<ChangingRestrictedDistributionStatus, RestrictedDistributionStatus>(
  ChangingRestrictedDistributionStatus.new,
);

class ChangingRestrictedDistributionStatus extends Notifier<RestrictedDistributionStatus> {
  @override
  RestrictedDistributionStatus build() => RestrictedDistributionStatus.unknown;

  void set(RestrictedDistributionStatus status) => state = status;
}

/// Starts unknown, then follows [changingRestrictedDistributionStatusProvider].
ProviderContainer containerWithChangingStatus() => ProviderContainer(overrides: [
      restrictedDistributionStatusProvider.overrideWith(
        (ref) => ref.watch(changingRestrictedDistributionStatusProvider),
      ),
    ]);

void changeRestrictedDistributionStatus(ProviderContainer container, RestrictedDistributionStatus status) =>
    container.read(changingRestrictedDistributionStatusProvider.notifier).set(status);
