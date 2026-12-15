import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/riverpod_composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

class ComposerRestrictedDistributionBindings extends Bindings {
  @override
  void dependencies() {
    // The only GetX access to the composer restricted distribution flag (ADR-0092).
    Get.put<ComposerRestrictedDistributionSource>(
      RiverpodComposerRestrictedDistributionSource(appProviderContainer),
      permanent: true,
    );
  }
}
