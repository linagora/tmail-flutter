import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_enabled_provider.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    // Keeps the provider alive, so each read checks that it rebuilt on its own.
    container.listen(delegationEnabledProvider, (_, __) {});
  });
  tearDown(() => container.dispose());

  bool isEnabled() => container.read(delegationEnabledProvider);
  void applySession() => container
      .read(activeAccountProvider.notifier)
      .applySession(DelegationFixtures.session());
  void applySessionWithoutDelegationCapability() => container
      .read(activeAccountProvider.notifier)
      .applySession(DelegationFixtures.sessionWithoutDelegationCapability());

  test('is on when the server has the delegation capability', () {
    applySession();

    expect(isEnabled(), isTrue);
  });

  test('is off when the server lacks the delegation capability', () {
    applySessionWithoutDelegationCapability();

    expect(isEnabled(), isFalse);
  });

  test('is off before a session is applied', () {

    expect(isEnabled(), isFalse);
  });

  test('follows a new session that drops the delegation capability', () {
    applySession();
    expect(isEnabled(), isTrue);

    applySessionWithoutDelegationCapability();

    expect(isEnabled(), isFalse);
  });
}
