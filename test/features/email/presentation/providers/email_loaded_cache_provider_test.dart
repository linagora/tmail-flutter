import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/email/presentation/providers/email_loaded_cache_provider.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final alice = DelegationFixtures.aliceAccountId;
  final emailId = EmailId(Id('newsletter'));
  final email = Email(id: emailId, preview: 'body');
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    container.read(emailLoadedCacheProvider).put(alice, emailId, email);
  });
  tearDown(() => container.dispose());

  Email? cachedBody() => container.read(emailLoadedCacheProvider).get(alice, emailId);

  test('keeps the loaded bodies while the shown account stays the same', () {
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session(state: 'state-2'));

    expect(cachedBody(), email);
  });

  test('drops the loaded bodies when another account is shown', () {
    DelegationFixtures.turnDelegationOn(container);
    container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);
    container.read(activeAccountProvider.notifier).selectPersonal();

    expect(cachedBody(), isNull);
  });

  test('empties the replaced cache so its bodies are released at once', () {
    final replaced = container.read(emailLoadedCacheProvider);

    container.invalidate(activeAccountProvider);
    container.read(activeAccountProvider);

    expect(replaced.get(alice, emailId), isNull);
  });

  test('drops the loaded bodies when a new dashboard or a logout clears the shown account', () {
    container.invalidate(activeAccountProvider);
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());

    expect(cachedBody(), isNull);
  });
}
