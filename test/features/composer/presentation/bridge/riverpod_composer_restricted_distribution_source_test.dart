import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/riverpod_composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

void main() {
  late ProviderContainer container;
  late RiverpodComposerRestrictedDistributionSource source;

  setUp(() {
    container = ProviderContainer(overrides: [
      restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.on),
    ]);
    source = RiverpodComposerRestrictedDistributionSource(container);
  });

  tearDown(() => container.dispose());

  test('should read the status of the shown account', () {
    expect(source.accountStatus, RestrictedDistributionStatus.on);
  });

  test('should start every composer unrestricted', () {
    expect(source.isRestrictedOf(null), isFalse);
    expect(source.isRestrictedOf('composer-1'), isFalse);
  });

  test('should write the flag into the provider of that composer only', () {
    source.setRestricted('composer-1', true);

    expect(container.read(composerRestrictedDistributionProvider('composer-1')), isTrue);
    expect(source.isRestrictedOf('composer-1'), isTrue);
    expect(source.isRestrictedOf('composer-2'), isFalse);
  });

  test('should toggle the flag of that composer back and forth', () {
    source.toggle('composer-1');
    expect(source.isRestrictedOf('composer-1'), isTrue);

    source.toggle('composer-1');
    expect(source.isRestrictedOf('composer-1'), isFalse);
  });

  test('should not send restricted WHEN the account is known to lack the dr label', () {
    final withoutLabel = ProviderContainer(overrides: [
      restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.off),
    ]);
    addTearDown(withoutLabel.dispose);
    final sourceWithoutLabel = RiverpodComposerRestrictedDistributionSource(withoutLabel);

    sourceWithoutLabel.setRestricted('composer-1', true);

    expect(sourceWithoutLabel.isRestrictedOf('composer-1'), isFalse);
  });

  test('should drop the flag of a closed composer and keep the others', () {
    source
      ..setRestricted('composer-1', true)
      ..setRestricted('composer-2', true);

    source.clear('composer-1');

    expect(source.isRestrictedOf('composer-1'), isFalse);
    expect(source.isRestrictedOf('composer-2'), isTrue);
  });
}
