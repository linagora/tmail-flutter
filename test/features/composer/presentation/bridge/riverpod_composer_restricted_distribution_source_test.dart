import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/riverpod_composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_restricted_distribution_notifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../../../../fixtures/composer_restricted_distribution_fixtures.dart';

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

  group('WHEN the account is known to lack the dr label', () {
    late ProviderContainer withoutLabel;
    late RiverpodComposerRestrictedDistributionSource sourceWithoutLabel;

    setUp(() {
      withoutLabel = ProviderContainer(overrides: [
        restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.off),
      ]);
      sourceWithoutLabel = RiverpodComposerRestrictedDistributionSource(withoutLabel);
    });

    tearDown(() => withoutLabel.dispose());

    test('should not send restricted', () {
      sourceWithoutLabel.setRestricted('composer-1', true);

      expect(sourceWithoutLabel.isRestrictedOf('composer-1'), isFalse);
    });

    test('should not lock the restriction', () {
      sourceWithoutLabel.setRequired('composer-1', true);

      expect(sourceWithoutLabel.isRequiredOf('composer-1'), isFalse);
      expect(withoutLabel.read(composerRestrictedDistributionLockedProvider('composer-1')), isFalse);
    });
  });

  test('should drop the flag of a closed composer and keep the others', () {
    source
      ..setRestricted('composer-1', true)
      ..setRestricted('composer-2', true);

    source.clear('composer-1');

    expect(source.isRestrictedOf('composer-1'), isFalse);
    expect(source.isRestrictedOf('composer-2'), isTrue);
  });

  group('listenRestrictionDropped:', () {
    late ProviderContainer changing;
    late RiverpodComposerRestrictedDistributionSource changingSource;
    late int dropCount;

    setUp(() {
      dropCount = 0;
      changing = containerWithChangingStatus();
      changingSource = RiverpodComposerRestrictedDistributionSource(changing);
    });

    tearDown(() => changing.dispose());

    void listen(String composerId) => changingSource.listenRestrictionDropped(composerId, () => dropCount++);

    for (final previous in [RestrictedDistributionStatus.unknown, RestrictedDistributionStatus.on]) {
      test('should report a drop WHEN the status turns off from $previous while the composer is restricted', () async {
        changeRestrictedDistributionStatus(changing, previous);
        await pumpEventQueue();
        changingSource.setRestricted('composer-1', true);
        listen('composer-1');

        changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
        await pumpEventQueue();

        expect(dropCount, 1);
      });
    }

    test('should not report a drop WHEN the status turns off while the composer is unrestricted', () async {
      listen('composer-1');

      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
      await pumpEventQueue();

      expect(dropCount, 0);
    });

    test('should not report a drop WHEN the status leaves off', () async {
      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
      await pumpEventQueue();
      changingSource.setRestricted('composer-1', true);
      listen('composer-1');

      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.unknown);
      await pumpEventQueue();
      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.on);
      await pumpEventQueue();

      expect(dropCount, 0);
    });

    test('should report only for the restricted composer WHEN two composers listen', () async {
      changingSource.setRestricted('composer-1', true);
      listen('composer-1');
      listen('composer-2');

      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
      await pumpEventQueue();

      expect(dropCount, 1);
    });

    test('should keep a single listener WHEN the same composer listens again', () async {
      changingSource.setRestricted('composer-1', true);
      listen('composer-1');
      listen('composer-1');

      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
      await pumpEventQueue();

      expect(dropCount, 1);
    });

    test('should stop reporting WHEN the composer is cleared', () async {
      changingSource.setRestricted('composer-1', true);
      listen('composer-1');

      changingSource
        ..clear('composer-1')
        ..setRestricted('composer-1', true);
      changeRestrictedDistributionStatus(changing, RestrictedDistributionStatus.off);
      await pumpEventQueue();

      expect(dropCount, 0);
    });
  });

  group('required restriction', () {
    test('should not require the restriction of a new composer', () {
      expect(source.isRequiredOf('composer-1'), isFalse);
    });

    test('should turn the restriction on WHEN it becomes required', () {
      source.setRequired('composer-1', true);

      expect(source.isRequiredOf('composer-1'), isTrue);
      expect(source.isRestrictedOf('composer-1'), isTrue);
      expect(source.isRequiredOf('composer-2'), isFalse);
    });

    test('should keep the restriction on WHEN it is no longer required', () {
      source
        ..setRequired('composer-1', true)
        ..setRequired('composer-1', false);

      expect(source.isRequiredOf('composer-1'), isFalse);
      expect(source.isRestrictedOf('composer-1'), isTrue);
    });

    test('should not toggle the restriction off WHILE it is required', () {
      source
        ..setRequired('composer-1', true)
        ..toggle('composer-1');

      expect(source.isRestrictedOf('composer-1'), isTrue);
    });

    test('should drop the requirement of a closed composer', () {
      source
        ..setRequired('composer-1', true)
        ..clear('composer-1');

      expect(source.isRequiredOf('composer-1'), isFalse);
      expect(source.isRestrictedOf('composer-1'), isFalse);
    });
  });
}
