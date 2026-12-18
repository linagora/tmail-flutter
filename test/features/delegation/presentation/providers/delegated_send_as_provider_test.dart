import 'package:delegation/model/delegated_account.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/get_delegated_accounts_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegated_accounts_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';

import '../../../../fixtures/delegated_to_me_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  late FakeDelegatedAccountRepository repository;
  late ProviderContainer container;
  final bobMailbox = ActiveAccount.delegated(DelegationFixtures.withSendAs(DelegationFixtures.session()), DelegationFixtures.bobAccountId);

  DelegatedAccount delegation(String username, {bool? sendAs}) =>
      DelegatedAccount(id: Id('owner-delegation'), username: username, sendAs: sendAs);

  Future<bool?> readSendAs(List<DelegatedAccount> delegations, {ActiveAccount? mailbox}) async {
    final sendAs = container.read(delegatedSendAsProvider(mailbox ?? bobMailbox).future);
    await pumpEventQueue();
    repository.pendingLoads.single.complete(delegations);
    return sendAs;
  }

  setUp(() {
    repository = FakeDelegatedAccountRepository();
    container = ProviderContainer.test(retry: (_, __) => null, overrides: [
      getDelegatedAccountsInteractorProvider.overrideWithValue(GetDelegatedAccountsInteractor(repository)),
    ]);
  });

  group('delegatedSendAsProvider', () {
    test('SHOULD allow sending as the owner WHEN the owner set sendAs', () async {
      expect(await readSendAs([delegation(DelegationFixtures.bobAddress, sendAs: true)]), isTrue);
    });

    test('SHOULD allow sending as the owner WHEN the server leaves sendAs out', () async {
      expect(await readSendAs([delegation(DelegationFixtures.bobAddress)]), isTrue);
    });

    test('SHOULD allow only on-behalf WHEN the owner turned sendAs off', () async {
      expect(await readSendAs([delegation(DelegationFixtures.bobAddress, sendAs: false)]), isFalse);
    });

    test('SHOULD find the owner whatever the case of the address', () async {
      expect(await readSendAs([delegation(DelegationFixtures.bobAddress.toUpperCase(), sendAs: false)]), isFalse);
    });

    test('SHOULD find the owner WHEN the session names them in another case', () async {
      final base = DelegationFixtures.withSendAs(DelegationFixtures.session());
      final bobAccount = base.accounts[DelegationFixtures.bobAccountId]!;
      final session = Session(
        base.capabilities,
        {
          ...base.accounts,
          DelegationFixtures.bobAccountId: Account(
            AccountName(DelegationFixtures.bobAddress.toUpperCase()),
            bobAccount.isPersonal,
            bobAccount.isReadOnly,
            bobAccount.accountCapabilities,
          ),
        },
        base.primaryAccounts,
        base.username,
        base.apiUrl,
        base.downloadUrl,
        base.uploadUrl,
        base.eventSourceUrl,
        base.state,
      );

      expect(
        await readSendAs(
          [delegation(DelegationFixtures.bobAddress, sendAs: false)],
          mailbox: ActiveAccount.delegated(session, DelegationFixtures.bobAccountId),
        ),
        isFalse,
      );
    });

    test('SHOULD NOT take the rule of another owner', () async {
      expect(await readSendAs([delegation(DelegationFixtures.carolAddress, sendAs: false)]), isNull);
    });

    test('SHOULD fail WHEN my delegations cannot be read', () async {
      final sendAs = container.read(delegatedSendAsProvider(bobMailbox).future);
      await pumpEventQueue();
      repository.pendingLoads.single.completeError(Exception('boom'));

      await expectLater(sendAs, throwsA(isA<GetDelegatedAccountsFailure>()));
    });
  });

  group('delegatedSendAsProvider retries:', () {
    test('SHOULD read three times, then keep the failure WHEN every read fails', () {
      fakeAsync((async) {
        final subscription = container.listen(delegatedSendAsProvider(bobMailbox), (_, __) {});
        async.flushMicrotasks();
        for (var read = 0; read < 3; read++) {
          repository.pendingLoads.last.completeError(Exception('offline'));
          async.elapse(const Duration(seconds: 7)); // past Riverpod's longest retry backoff of 6.4 s
        }

        expect(repository.pendingLoads, hasLength(3));
        expect(container.read(delegatedSendAsProvider(bobMailbox)).error, isA<GetDelegatedAccountsFailure>());
        subscription.close();
      });
    });
  });

  group('retryDelegatedSendAsRead', () {
    test('should retry a failed read twice, then stop', () {
      final failure = Exception('offline');
      expect([0, 1, 2].map((retryCount) => retryDelegatedSendAsRead(retryCount, failure) != null), [true, true, false]);
    });

    test('SHOULD NOT retry a programming error', () {
      expect(retryDelegatedSendAsRead(0, StateError('bug')), isNull);
    });
  });
}
