import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/riverpod_composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/main/bindings/composer/composer_restricted_distribution_bindings.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

void main() {
  const composerId = 'composer-1';

  tearDown(() {
    appProviderContainer.invalidate(composerRestrictedDistributionProvider(composerId));
    Get.reset();
  });

  test('should register a source that writes the flag into the app container', () {
    ComposerRestrictedDistributionBindings().dependencies();

    final source = Get.find<ComposerRestrictedDistributionSource>();
    source.setRestricted(composerId, true);

    expect(source, isA<RiverpodComposerRestrictedDistributionSource>());
    expect(appProviderContainer.read(composerRestrictedDistributionProvider(composerId)), isTrue);
  });
}
