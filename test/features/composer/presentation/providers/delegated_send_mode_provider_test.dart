import 'package:delegation/model/delegated_account.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/delegated_send_mode_provider.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegated_accounts_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/notifier/account_identities_notifier.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/local/local_cache_managers_providers.dart';

import '../../../../fixtures/delegated_to_me_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

class _LoadedIdentities extends AccountIdentitiesNotifier {
  final List<Identity>? identities;

  _LoadedIdentities(this.identities);

  @override
  GetAllIdentitiesSuccess? build(AccountId accountId) =>
      identities == null ? null : GetAllIdentitiesSuccess(identities, null);
}

typedef _WriteResult = Future<bool> Function();

class _UnwritablePreferences extends Fake implements SharedPreferences {
  final _WriteResult writeResult;

  _UnwritablePreferences(this.writeResult);

  @override
  bool? getBool(String key) => null;

  @override
  Future<bool> setBool(String key, bool value) => writeResult();

  @override
  Future<bool> remove(String key) => writeResult();
}

void main() {
  const sendOnBehalfKey = 'send_on_behalf:${DelegationFixtures.aliceAddress}:${DelegationFixtures.bobAddress}';
  final bobMailbox = ActiveAccount.delegated(DelegationFixtures.withSendAs(DelegationFixtures.session()), DelegationFixtures.bobAccountId);
  final bareWriter = EmailAddress(null, DelegationFixtures.aliceAddress);
  late FakeDelegatedAccountRepository repository;
  late SharedPreferences preferences;

  Identity identity(String? name, String email) => Identity(name: name, email: email);

  Future<ProviderContainer> makeContainer({
    Map<String, Object> preferenceValues = const {},
    List<Identity>? identities,
    bool retries = false,
  }) async {
    SharedPreferences.setMockInitialValues(preferenceValues);
    preferences = await SharedPreferences.getInstance();
    return ProviderContainer.test(retry: retries ? null : (_, __) => null, overrides: [
      getDelegatedAccountsInteractorProvider.overrideWithValue(GetDelegatedAccountsInteractor(repository)),
      sharedPreferencesProvider.overrideWithValue(preferences),
      accountIdentitiesProvider.overrideWith2((_) => _LoadedIdentities(identities)),
    ]);
  }

  Future<DelegatedSendMode> readMode(ProviderContainer container, Object delegations) async {
    container.listen(delegatedSendModeProvider(bobMailbox), (_, __) {});
    await pumpEventQueue();
    final load = repository.pendingLoads.single;
    if (delegations is List<DelegatedAccount>) {
      load.complete(delegations);
    } else {
      load.completeError(delegations);
    }
    await pumpEventQueue();
    return container.read(delegatedSendModeProvider(bobMailbox));
  }

  DelegatedAccount bob({bool? sendAs}) =>
      DelegatedAccount(id: Id('bob-delegation'), username: DelegationFixtures.bobAddress, sendAs: sendAs);

  setUp(() => repository = FakeDelegatedAccountRepository());

  tearDown(() {
    for (final load in repository.pendingLoads) {
      if (!load.isCompleted) load.complete([]);
    }
  });

  group('delegatedSendModeProvider', () {
    test('SHOULD be pending WHEN the owner\'s rule is still loading', () async {
      final container = await makeContainer();

      expect(
        container.read(delegatedSendModeProvider(bobMailbox)),
        DelegatedSendMode(right: DelegateSendRight.pending, isOnBehalfChosen: false, writer: bareWriter),
      );
    });

    test('SHOULD let me choose WHEN the owner lets me send as them', () async {
      final container = await makeContainer();

      expect((await readMode(container, [bob(sendAs: true)])).right, DelegateSendRight.choosable);
    });

    test('SHOULD allow only on-behalf WHEN the owner turned sendAs off', () async {
      final container = await makeContainer();

      expect((await readMode(container, [bob(sendAs: false)])).right, DelegateSendRight.onBehalfOnly);
    });

    test('SHOULD send as the owner WHEN the owner is not in my delegations', () async {
      final container = await makeContainer();

      expect((await readMode(container, <DelegatedAccount>[])).right, DelegateSendRight.asOwner);
    });

    test('SHOULD stay pending WHEN the owner\'s rule failed once and is being read again', () async {
      final container = await makeContainer();

      expect((await readMode(container, Exception('boom'))).right, DelegateSendRight.pending);
    });

    test('SHOULD allow only on-behalf WHEN every read of the owner\'s rule fails', () async {
      final container = await makeContainer();

      fakeAsync((async) {
        container.listen(delegatedSendModeProvider(bobMailbox), (_, __) {});
        async.flushMicrotasks();
        for (var read = 0; read < 3; read++) {
          repository.pendingLoads.last.completeError(Exception('offline'));
          async.elapse(const Duration(seconds: 7)); // past Riverpod's longest retry backoff of 6.4 s
        }

        expect(repository.pendingLoads, hasLength(3));
        expect(container.read(delegatedSendModeProvider(bobMailbox)).right, DelegateSendRight.onBehalfOnly);
      });
    });

    test('SHOULD stay pending WHEN a refresh fails and is retried while the earlier rule is kept', () async {
      final container = await makeContainer(retries: true);

      fakeAsync((async) {
        container.listen(delegatedSendModeProvider(bobMailbox), (_, __) {});
        async.flushMicrotasks();
        repository.pendingLoads.last.complete([bob(sendAs: true)]);
        async.flushMicrotasks();
        container.invalidate(delegatedSendAsProvider(bobMailbox));
        async.elapse(const Duration(milliseconds: 1));
        expect(repository.pendingLoads, hasLength(2));
        repository.pendingLoads.last.completeError(Exception('offline'));
        async.flushMicrotasks();

        expect(container.read(delegatedSendModeProvider(bobMailbox)).right, DelegateSendRight.pending);
      });
    });

    test('SHOULD follow the owner\'s rule WHEN a read again succeeds after a failure', () async {
      final container = await makeContainer();

      fakeAsync((async) {
        container.listen(delegatedSendModeProvider(bobMailbox), (_, __) {});
        async.flushMicrotasks();
        repository.pendingLoads.last.completeError(Exception('offline'));
        async.elapse(const Duration(seconds: 1)); // past Riverpod's first retry backoff of 200 ms
        repository.pendingLoads.last.complete([bob(sendAs: true)]);
        async.flushMicrotasks();

        expect(repository.pendingLoads, hasLength(2));
        expect(container.read(delegatedSendModeProvider(bobMailbox)).right, DelegateSendRight.choosable);
      });
    });

    test('SHOULD carry my remembered choice', () async {
      final container = await makeContainer(preferenceValues: {sendOnBehalfKey: true});

      expect((await readMode(container, [bob(sendAs: true)])).isOnBehalfChosen, isTrue);
    });

    test('SHOULD name me after my own identity, whatever the case of its address', () async {
      final container = await makeContainer(identities: [
        identity('Bob', DelegationFixtures.bobAddress),
        identity(' Alice Writer ', ' ${DelegationFixtures.aliceAddress.toUpperCase()} '),
      ]);

      expect(
        container.read(delegatedSendModeProvider(bobMailbox)).writer,
        EmailAddress('Alice Writer', DelegationFixtures.aliceAddress),
      );
    });

    test('SHOULD name me by address only WHEN my own identity has a blank name', () async {
      final container = await makeContainer(identities: [identity('  ', DelegationFixtures.aliceAddress)]);

      expect(container.read(delegatedSendModeProvider(bobMailbox)).writer, bareWriter);
    });

    test('SHOULD name me by address only WHEN my own identity is named after its address', () async {
      final container = await makeContainer(identities: [identity(' ${DelegationFixtures.aliceAddress.toUpperCase()} ', DelegationFixtures.aliceAddress)]);

      expect(container.read(delegatedSendModeProvider(bobMailbox)).writer, bareWriter);
    });

    test('SHOULD send as my address WHEN my username is not an address', () async {
      final container = await makeContainer(identities: [identity('Alice', DelegationFixtures.aliceAddress)]);
      final session = DelegationFixtures.withSendAs(DelegationFixtures.session(username: 'alice'));
      final mailbox = ActiveAccount.delegated(session, DelegationFixtures.bobAccountId);

      expect(container.read(delegatedSendModeProvider(mailbox)).writer, EmailAddress('Alice', DelegationFixtures.aliceAddress));
    });

    test('SHOULD name me by address only WHEN I have no own identity', () async {
      final container = await makeContainer(identities: [identity('Bob', DelegationFixtures.bobAddress)]);

      expect(container.read(delegatedSendModeProvider(bobMailbox)).writer, bareWriter);
    });
  });

  group('sendOnBehalfChoiceProvider', () {
    test('SHOULD NOT be chosen WHEN nothing is remembered', () async {
      final container = await makeContainer();

      expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isFalse);
    });

    test('SHOULD read a choice saved with other letter cases', () async {
      final container = await makeContainer(preferenceValues: {sendOnBehalfKey: true});
      final base = DelegationFixtures.withSendAs(DelegationFixtures.session(username: DelegationFixtures.aliceAddress.toUpperCase()));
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
      final upperBobMailbox = ActiveAccount.delegated(session, DelegationFixtures.bobAccountId);

      expect(container.read(sendOnBehalfChoiceOf(upperBobMailbox)), isTrue);
    });

    test('SHOULD NOT read a choice made for another owner', () async {
      final container = await makeContainer(preferenceValues: {
        'send_on_behalf:${DelegationFixtures.aliceAddress}:${DelegationFixtures.carolAddress}': true,
      });

      expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isFalse);
    });

    test('SHOULD remember it WHEN turned on, and forget it WHEN turned off', () async {
      final container = await makeContainer();
      final choice = container.read(sendOnBehalfChoiceOf(bobMailbox).notifier);

      await choice.toggle();
      expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isTrue);
      expect(preferences.getBool(sendOnBehalfKey), isTrue);

      await choice.toggle();
      expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isFalse);
      expect(preferences.containsKey(sendOnBehalfKey), isFalse);
    });
  });

  group('sendOnBehalfChoiceProvider WHEN the device cannot store it:', () {
    final writeFailures = <String, _WriteResult>{
      'the write throws': () => Future.error(Exception('disk full')),
      'the write returns false': () => Future.value(false),
    };

    for (final failure in writeFailures.entries) {
      test('SHOULD still apply each turn for this run without throwing WHEN ${failure.key}', () async {
        final container = ProviderContainer.test(overrides: [
          sharedPreferencesProvider.overrideWithValue(_UnwritablePreferences(failure.value)),
        ]);
        final choice = container.read(sendOnBehalfChoiceOf(bobMailbox).notifier);

        await choice.toggle();
        expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isTrue);

        await choice.toggle();
        expect(container.read(sendOnBehalfChoiceOf(bobMailbox)), isFalse);
      });
    }
  });

  group('DelegatedSendMode', () {
    DelegatedSendMode mode(DelegateSendRight right, {bool chosen = false}) =>
        DelegatedSendMode(right: right, isOnBehalfChosen: chosen, writer: bareWriter);

    test('SHOULD send on behalf only WHEN the owner allows only that, or I chose it', () {
      expect(mode(DelegateSendRight.onBehalfOnly).isSendingOnBehalf, isTrue);
      expect(mode(DelegateSendRight.choosable, chosen: true).isSendingOnBehalf, isTrue);
      expect(mode(DelegateSendRight.choosable).isSendingOnBehalf, isFalse);
      expect(mode(DelegateSendRight.asOwner, chosen: true).isSendingOnBehalf, isFalse);
      expect(mode(DelegateSendRight.pending, chosen: true).isSendingOnBehalf, isFalse);
    });

    test('SHOULD offer the choice only WHEN the owner lets me choose', () {
      expect(
        DelegateSendRight.values.where((right) => mode(right).canChooseSendOnBehalf),
        [DelegateSendRight.choosable],
      );
    });

    test('SHOULD count on-behalf as picked by me only WHEN the owner lets me choose and I chose it', () {
      expect(
        DelegateSendRight.values.where((right) => mode(right, chosen: true).isOnBehalfPickedByMe),
        [DelegateSendRight.choosable],
      );
      expect(mode(DelegateSendRight.choosable).isOnBehalfPickedByMe, isFalse);
    });

    test('SHOULD keep my choice and name WHEN falling back to on-behalf only', () {
      expect(
        mode(DelegateSendRight.pending, chosen: true).onBehalfOnly,
        mode(DelegateSendRight.onBehalfOnly, chosen: true),
      );
    });

    test('SHOULD show the on-behalf fallback WHEN the rule is still loading', () {
      expect(mode(DelegateSendRight.pending).shown, mode(DelegateSendRight.onBehalfOnly));
      expect(mode(DelegateSendRight.pending).shown.isSendingOnBehalf, isTrue);
    });

    test('SHOULD show the known rule as it is WHEN it has loaded', () {
      for (final right in DelegateSendRight.values.where((right) => right != DelegateSendRight.pending)) {
        expect(mode(right, chosen: true).shown, mode(right, chosen: true));
      }
    });
  });
}
