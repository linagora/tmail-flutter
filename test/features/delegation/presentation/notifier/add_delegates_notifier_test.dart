import 'dart:async';

import 'package:delegation/model/delegate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/add_delegates_form.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/add_delegates_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

import '../../../../fixtures/delegate_fakes.dart';
import '../../../../fixtures/delegation_fixtures.dart';

Future<void> _untilRepositoryCalled() => Future<void>.delayed(Duration.zero);

void main() {
  const daveAddress = 'dave@domain.tld';

  late ProviderContainer container;
  late FakeDelegateRepository repository;
  late Session session;

  AddDelegatesNotifier notifier() => container.read(addDelegatesProvider.notifier);
  AddDelegatesForm form() => container.read(addDelegatesProvider);

  DelegateAddressRefusal? pick(
    String address, {
    String ownUsername = DelegationFixtures.aliceAddress,
    Set<String> delegates = const {},
    Set<String> teamMailboxes = const {},
  }) =>
      notifier().pick(
        EmailAddress(null, address),
        ownUsername: ownUsername,
        delegateUsernames: delegates,
        teamMailboxEmails: teamMailboxes,
      );

  void type(
    String text, {
    String ownUsername = DelegationFixtures.aliceAddress,
    Set<String> delegates = const {},
    Set<String> teamMailboxes = const {},
  }) =>
      notifier().typeAddress(
        text,
        ownUsername: ownUsername,
        delegateUsernames: delegates,
        teamMailboxEmails: teamMailboxes,
      );

  Future<AddDelegatesSubmission> submitWith(AddDelegatesResult Function() reply) async {
    final submit = notifier().submit(session);
    await _untilRepositoryCalled();
    repository.pendingAdds.last.complete(reply());
    return submit;
  }

  setUp(() {
    repository = FakeDelegateRepository();
    session = DelegationFixtures.session();
    container = ProviderContainer(overrides: [
      delegateRepositoryProvider.overrideWithValue(repository),
    ]);
    container.listen(addDelegatesProvider, (_, __) {});
  });

  tearDown(() => container.dispose());

  group('pick', () {
    test('should add a trimmed chip for a valid address', () {
      expect(pick('  ${DelegationFixtures.bobAddress} '), isNull);

      expect(form().candidates, [DelegateCandidate(EmailAddress(null, DelegationFixtures.bobAddress))]);
    });

    test('should keep the typed case of an address', () {
      pick('Bob@Domain.tld');

      expect(form().candidates.single.username, 'Bob@Domain.tld');
    });

    test('should keep the contact name of a picked suggestion', () {
      notifier().pick(
        EmailAddress('Bob', DelegationFixtures.bobAddress),
        ownUsername: DelegationFixtures.aliceAddress,
        delegateUsernames: const {},
        teamMailboxEmails: const {},
      );

      expect(form().candidates.single.emailAddress, EmailAddress('Bob', DelegationFixtures.bobAddress));
    });

    test('should accept a localhost address when I am on localhost', () {
      expect(pick('bob@localhost', ownUsername: 'alice@localhost'), isNull);
    });

    test('should refuse an invalid address', () {
      expect(pick('not-an-address'), DelegateAddressRefusal.invalid);
      expect(form().candidates, isEmpty);
    });

    test('should refuse my own address whatever its case', () {
      expect(pick('ALICE@domain.tld'), DelegateAddressRefusal.yourself);
      expect(form().candidates, isEmpty);
    });

    test('should refuse my own address when the session username is not lowercase', () {
      final refusal = notifier().pick(
        EmailAddress(null, DelegationFixtures.aliceAddress),
        ownUsername: DelegationFixtures.aliceAddress.toUpperCase(),
        delegateUsernames: const {},
        teamMailboxEmails: const {},
      );

      expect(refusal, DelegateAddressRefusal.yourself);
    });

    test('should refuse an existing delegate whatever its case', () {
      expect(
        pick('Bob@Domain.tld', delegates: {DelegationFixtures.bobAddress}),
        DelegateAddressRefusal.alreadyDelegate,
      );
      expect(form().candidates, isEmpty);
    });

    test('should refuse an address already picked whatever its case', () {
      pick(DelegationFixtures.bobAddress);

      expect(pick('BOB@domain.tld'), DelegateAddressRefusal.alreadyPicked);
      expect(form().candidates, hasLength(1));
    });

    test('should refuse an address of another domain and keep it as the shown refusal', () {
      expect(pick(' bob@other.tld '), DelegateAddressRefusal.otherDomain);

      expect(form().candidates, isEmpty);
      expect(form().refusal, (reason: DelegateAddressRefusal.otherDomain, address: 'bob@other.tld'));
    });

    test('should refuse an address of a subdomain of mine', () {
      expect(pick('bob@sub.domain.tld'), DelegateAddressRefusal.otherDomain);
    });

    test('should accept my domain whatever its case', () {
      expect(pick('bob@DOMAIN.TLD'), isNull);
      expect(pick('carol@domain.tld', ownUsername: 'ALICE@DOMAIN.TLD'), isNull);
    });

    test('should accept an address of another domain when my username has none', () {
      expect(pick('erin@other-domain.tld', ownUsername: 'alice'), isNull);

      expect(form().candidates.single.username, 'erin@other-domain.tld');
      expect(form().refusal, isNull);
    });

    test('should refuse a team mailbox whatever its case', () {
      expect(
        pick('Team@Domain.tld', teamMailboxes: {'team@domain.tld'}),
        DelegateAddressRefusal.teamMailbox,
      );
      expect(form().candidates, isEmpty);
    });

    test('should drop the shown refusal once the typed text changes', () {
      pick('bob@other.tld');

      type('bob@');

      expect(form().refusal, isNull);
    });
  });

  group('refuseTeamMailboxes', () {
    const teamAddress = 'team@domain.tld';

    test('should drop every team mailbox chip whatever its case and flag them', () {
      pick('Team@Domain.tld');
      pick(DelegationFixtures.bobAddress);
      pick('sales@domain.tld');

      notifier().refuseTeamMailboxes({teamAddress, 'sales@domain.tld'});

      expect(form().candidates.map((candidate) => candidate.username), [DelegationFixtures.bobAddress]);
      expect(form().hasDroppedTeamMailboxes, isTrue);
    });

    test('should keep the refusal of the typed address when it drops a chip', () {
      pick(teamAddress);
      pick('erin@other.tld');

      notifier().refuseTeamMailboxes({teamAddress});

      expect(form().refusal, (reason: DelegateAddressRefusal.otherDomain, address: 'erin@other.tld'));
      expect(form().hasDroppedTeamMailboxes, isTrue);
    });

    test('should keep the flag when a chip is removed and clear it when the address is edited', () {
      pick(teamAddress);
      pick(DelegationFixtures.bobAddress);
      notifier().refuseTeamMailboxes({teamAddress});

      notifier().unpick(form().candidates.single);
      expect(form().hasDroppedTeamMailboxes, isTrue);

      type('carol');
      expect(form().hasDroppedTeamMailboxes, isFalse);
    });

    test('should keep the chips and the shown refusal when none is a team mailbox', () {
      pick(DelegationFixtures.bobAddress);
      pick('bob@other.tld');

      notifier().refuseTeamMailboxes({teamAddress});

      expect(form().candidates, hasLength(1));
      expect(form().refusal?.reason, DelegateAddressRefusal.otherDomain);
      expect(form().hasDroppedTeamMailboxes, isFalse);
    });

    test('should refuse the typed address once the list shows it is a team mailbox', () {
      type(teamAddress);

      notifier().refuseTeamMailboxes({'Team@Domain.tld'});

      expect(form().refusal, (reason: DelegateAddressRefusal.teamMailbox, address: teamAddress));
      expect(form().canAdd, isFalse);
    });

    test('should leave a typed address alone when it is not a team mailbox', () {
      type(daveAddress);

      notifier().refuseTeamMailboxes({teamAddress});

      expect(form().refusal, isNull);
      expect(form().canAdd, isTrue);
    });

    test('should not drop a chip while submitting', () async {
      pick(teamAddress);
      unawaited(notifier().submit(session));

      notifier().refuseTeamMailboxes({teamAddress});

      expect(form().candidates, hasLength(1));
    });
  });

  group('unpick', () {
    test('should remove the chip', () {
      pick(DelegationFixtures.bobAddress);
      pick(DelegationFixtures.carolAddress);

      notifier().unpick(form().candidates.first);

      expect(form().candidates.map((candidate) => candidate.username), [DelegationFixtures.carolAddress]);
    });

    test('should not remove a chip while submitting', () async {
      pick(DelegationFixtures.bobAddress);
      unawaited(notifier().submit(session));

      notifier().unpick(form().candidates.single);

      expect(form().candidates, hasLength(1));
    });
  });

  group('typeAddress', () {
    test('should refuse a typed address of another domain at once', () {
      type(' eve@other.org ');

      expect(form().refusal, (reason: DelegateAddressRefusal.otherDomain, address: 'eve@other.org'));
    });

    test('should refuse my own address typed in another case at once', () {
      type(DelegationFixtures.aliceAddress.toUpperCase());

      expect(form().refusal?.reason, DelegateAddressRefusal.yourself);
    });

    test('should refuse my own address typed when my username is in another case', () {
      type(DelegationFixtures.aliceAddress, ownUsername: 'Alice@Domain.tld');

      expect(form().refusal?.reason, DelegateAddressRefusal.yourself);
    });

    test('should keep the refusal shown on Add when the same text is reported again', () {
      type('char');
      pick('char');
      type('char');

      expect(form().refusal?.reason, DelegateAddressRefusal.invalid);
    });

    test('should refuse a typed team mailbox at once', () {
      type('team@domain.tld', teamMailboxes: {'Team@Domain.tld'});

      expect(form().refusal?.reason, DelegateAddressRefusal.teamMailbox);
    });

    test('should refuse a typed current delegate at once', () {
      type(DelegationFixtures.bobAddress, delegates: {DelegationFixtures.bobAddress});

      expect(form().refusal?.reason, DelegateAddressRefusal.alreadyDelegate);
    });

    test('should say at once that a typed address is already a chip', () {
      pick(DelegationFixtures.bobAddress);
      type(DelegationFixtures.bobAddress);

      expect(form().refusal?.reason, DelegateAddressRefusal.alreadyPicked);
    });

    test('should not refuse text that is not a whole address yet', () {
      type('eve@other');

      expect(form().refusal, isNull);
      expect(form().pendingAddress, 'eve@other');
    });

    test('should keep Add off without a message while the own domain is still being typed', () {
      type('bob@domain.tl');

      expect(form().refusal, (reason: DelegateAddressRefusal.unfinishedOwnDomain, address: 'bob@domain.tl'));
      expect(form().canAdd, isFalse);
      expect(pick('bob@domain.tl'), DelegateAddressRefusal.otherDomain);
    });

    test('should say another domain at once when the typed domain only starts with mine', () {
      type('bob@domain.tldx');

      expect(form().refusal?.reason, DelegateAddressRefusal.otherDomain);
    });

    test('should not keep a refusal for text typed during a request once it fails', () async {
      pick(DelegationFixtures.bobAddress);
      final submit = notifier().submit(session);
      await _untilRepositoryCalled();
      type(daveAddress);
      repository.pendingAdds.last.completeError(Exception('boom'));
      await submit;

      expect(form().refusal, isNull);
      expect(form().canAdd, isTrue);
    });

    test('should not refuse a typed address the rules allow', () {
      type(daveAddress);

      expect(form().refusal, isNull);
    });

    test('should drop the refusal once a refused typed address is edited into an allowed one', () {
      type('eve@other.org');
      type(daveAddress);

      expect(form().refusal, isNull);
    });

    test('should clear the dropped team mailboxes flag when a refused address is typed', () {
      pick('team@domain.tld');
      pick(DelegationFixtures.bobAddress);
      notifier().refuseTeamMailboxes({'team@domain.tld'});

      type('eve@other.org');

      expect(form().hasDroppedTeamMailboxes, isFalse);
      expect(form().refusal?.reason, DelegateAddressRefusal.otherDomain);
    });
  });

  group('canAdd', () {
    test('should be false without a chip or typed text', () {
      expect(form().canAdd, isFalse);
    });

    test('should be false for blank typed text', () {
      type('   ');

      expect(form().canAdd, isFalse);
    });

    test('should be true for typed text alone', () {
      type(DelegationFixtures.bobAddress);

      expect(form().canAdd, isTrue);
    });

    test('should be true once a chip is picked', () {
      pick(DelegationFixtures.bobAddress);

      expect(form().canAdd, isTrue);
    });

    test('should be true for a typed localhost address', () {
      type('bob@localhost', ownUsername: 'alice');

      expect(form().canAdd, isTrue);
    });

    test('should be true for a typed localhost address in upper case', () {
      type('Bob@LOCALHOST', ownUsername: 'alice');

      expect(form().canAdd, isTrue);
    });

    test('should be false for typed text that is not an address', () {
      type('char');

      expect(form().canAdd, isFalse);
    });

    test('should be false for typed text that is not an address, even with a chip', () {
      pick(DelegationFixtures.bobAddress);
      type('char');

      expect(form().canAdd, isFalse);
    });

    test('should be false as soon as the typed address is refused', () {
      type('eve@other.org');

      expect(form().canAdd, isFalse);
    });

    test('should be true again once the refused typed address is edited', () {
      type('eve@other.org');
      type(daveAddress);

      expect(form().canAdd, isTrue);
    });

    test('should be true when the typed address is already a chip', () {
      pick(DelegationFixtures.bobAddress);
      type(DelegationFixtures.bobAddress);
      pick(DelegationFixtures.bobAddress);

      expect(form().refusal?.reason, DelegateAddressRefusal.alreadyPicked);
      expect(form().canAdd, isTrue);
    });

    test('should be true for the typed address when the refusal is for another address', () {
      type(daveAddress);
      pick(DelegationFixtures.aliceAddress);

      expect(form().refusal?.reason, DelegateAddressRefusal.yourself);
      expect(form().canAdd, isTrue);
    });
  });

  test('should ignore submit and send nothing without a chip, even with typed text', () async {
    type(DelegationFixtures.bobAddress);

    expect(await notifier().submit(session), isA<AddDelegatesIgnored>());
    expect(repository.addCalls, isEmpty);
  });

  group('submit', () {
    setUp(() {
      pick(DelegationFixtures.bobAddress);
      pick(DelegationFixtures.carolAddress);
    });

    test('should send one request with every chip and mark the form submitting', () async {
      unawaited(notifier().submit(session));
      await _untilRepositoryCalled();

      expect(repository.addCalls, [
        {DelegationFixtures.bobAddress, DelegationFixtures.carolAddress},
      ]);
      expect(form().isSubmitting, isTrue);
    });

    test('should refuse a pick while the request runs and keep only the chips it sends', () async {
      unawaited(notifier().submit(session));
      await _untilRepositoryCalled();

      expect(pick(daveAddress), DelegateAddressRefusal.submitting);
      expect(form().candidates.map((candidate) => candidate.username),
          [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress]);
    });

    test('should send only one request on a repeat tap', () async {
      final first = notifier().submit(session);
      final repeat = await notifier().submit(session);
      await _untilRepositoryCalled();
      repository.pendingAdds.single.complete(AddDelegatesResult(
        addedUsernames: [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress],
        rejectedUsernames: const {},
      ));
      await first;

      expect(repeat, isA<AddDelegatesIgnored>());
      expect(repository.addCalls, hasLength(1));
    });

    test('should keep the chips when every address is added', () async {
      final expected = AddDelegatesResult(
        addedUsernames: [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress],
        rejectedUsernames: const {},
        delegates: [Delegate(id: Id('bob-delegate'), username: DelegationFixtures.bobAddress)],
      );

      final result = await submitWith(() => expected);

      expect(result, isA<AddDelegatesSucceeded>().having((done) => done.result, 'result', expected));
      expect(form(), AddDelegatesForm(
        candidates: [
          DelegateCandidate(EmailAddress(null, DelegationFixtures.bobAddress)),
          DelegateCandidate(EmailAddress(null, DelegationFixtures.carolAddress)),
        ],
      ));
    });

    test('should keep only the rejected chips, marked', () async {
      final result = await submitWith(() => AddDelegatesResult(
            addedUsernames: [DelegationFixtures.bobAddress],
            rejectedUsernames: {DelegationFixtures.carolAddress: SetError(SetError.invalidArguments)},
          ));

      expect((result as AddDelegatesSucceeded).result.addedUsernames, [DelegationFixtures.bobAddress]);
      expect(form(), AddDelegatesForm(
        candidates: [DelegateCandidate(EmailAddress(null, DelegationFixtures.carolAddress), isRejected: true)],
      ));
      expect(form().canAdd, isFalse);
    });

    test('should allow Add again once the rejected chips are removed and a new one is picked', () async {
      await submitWith(() => AddDelegatesResult(
            addedUsernames: const [],
            rejectedUsernames: {DelegationFixtures.carolAddress: null, DelegationFixtures.bobAddress: null},
          ));

      for (final candidate in [...form().candidates]) {
        notifier().unpick(candidate);
      }
      pick(daveAddress);

      expect(form().canAdd, isTrue);
    });

    test('should keep every chip and report a failure when the request fails', () async {
      final submit = notifier().submit(session);
      await _untilRepositoryCalled();
      repository.pendingAdds.last.completeError(Exception('boom'));

      expect(await submit, isA<AddDelegatesFailed>());
      expect(form().isSubmitting, isFalse);
      expect(form().candidates.map((candidate) => candidate.username),
          [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress]);
    });

    test('should drop a team mailbox chip kept after a failed request when the list loaded meanwhile', () async {
      final teamMailboxLookup = Completer<Set<String>>();
      container.dispose();
      container = ProviderContainer(overrides: [
        delegateRepositoryProvider.overrideWithValue(repository),
        teamMailboxEmailsProvider.overrideWith((ref, _) => teamMailboxLookup.future),
      ]);
      container.listen(addDelegatesProvider, (_, __) {});
      container.listen(teamMailboxEmailsProvider(session), (_, __) {});
      pick(DelegationFixtures.bobAddress);
      pick(DelegationFixtures.carolAddress);

      final submit = notifier().submit(session);
      await _untilRepositoryCalled();
      teamMailboxLookup.complete({DelegationFixtures.bobAddress});
      await container.read(teamMailboxEmailsProvider(session).future);
      notifier().refuseTeamMailboxes({DelegationFixtures.bobAddress});
      repository.pendingAdds.last.completeError(Exception('boom'));

      expect(await submit, isA<AddDelegatesFailed>());
      expect(form().candidates.map((candidate) => candidate.username), [DelegationFixtures.carolAddress]);
      expect(form().hasDroppedTeamMailboxes, isTrue);
    });

    test('should still return the result when the provider is disposed meanwhile', () async {
      final submit = notifier().submit(session);
      await _untilRepositoryCalled();
      container.dispose();
      final expected = AddDelegatesResult(
        addedUsernames: [DelegationFixtures.bobAddress, DelegationFixtures.carolAddress],
        rejectedUsernames: const {},
      );
      repository.pendingAdds.last.complete(expected);

      expect(await submit, isA<AddDelegatesSucceeded>().having((done) => done.result, 'result', expected));
    });
  });

  group('sendAs', () {
    setUp(() => pick(DelegationFixtures.bobAddress));

    test('should let new delegates send as me by default', () async {
      expect(form().sendAs, isTrue);

      await submitWith(() => AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));

      expect(repository.addSendAs, [true]);
    });

    test('should send sendAs false once it is switched off', () async {
      notifier().setSendAs(false);

      await submitWith(() => AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));

      expect(repository.addSendAs, [false]);
    });

    test('should send sendAs true when it is switched off then on again', () async {
      notifier()
        ..setSendAs(false)
        ..setSendAs(true);

      await submitWith(() => AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));

      expect(repository.addSendAs, [true]);
    });

    test('should not change sendAs while submitting', () async {
      notifier().setSendAs(false);
      final submit = notifier().submit(session);
      await _untilRepositoryCalled();

      notifier().setSendAs(true);

      expect(form().sendAs, isFalse);
      repository.pendingAdds.single.complete(AddDelegatesResult(addedUsernames: [DelegationFixtures.bobAddress], rejectedUsernames: const {}));
      await submit;
      expect(repository.addSendAs, [false]);
    });

    test('should keep sendAs on the form of the rejected chips', () async {
      notifier().setSendAs(false);

      await submitWith(() => AddDelegatesResult(
            addedUsernames: const [],
            rejectedUsernames: {DelegationFixtures.bobAddress: SetError(SetError.invalidArguments)},
          ));

      expect(form().sendAs, isFalse);
      expect(form().candidates.single.isRejected, isTrue);
    });

    test('should keep sendAs after a failed request', () async {
      notifier().setSendAs(false);
      final submit = notifier().submit(session);
      await _untilRepositoryCalled();
      repository.pendingAdds.single.completeError(Exception('boom'));
      await submit;

      expect(form().sendAs, isFalse);
    });
  });
}
