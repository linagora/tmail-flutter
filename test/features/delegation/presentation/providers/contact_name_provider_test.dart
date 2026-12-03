import 'package:contact/contact/model/autocomplete_capability.dart';
import 'package:contact/contact/model/capability_contact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/autocomplete/auto_complete_pattern.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/composer/domain/repository/auto_complete_repository.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _FakeAutoCompleteRepository implements AutoCompleteRepository {
  _FakeAutoCompleteRepository(this.contacts);

  final List<EmailAddress> contacts;
  final List<AutoCompletePattern> patterns = [];

  @override
  Future<List<EmailAddress>> getAutoComplete(AutoCompletePattern autoCompletePattern) async {
    patterns.add(autoCompletePattern);
    return contacts;
  }
}

void main() {
  late Session session;
  late ProviderContainer container;
  late _FakeAutoCompleteRepository repository;

  void build(List<EmailAddress> contacts) {
    repository = _FakeAutoCompleteRepository(contacts);
    container = ProviderContainer(overrides: [
      delegateAutoCompleteInteractorProvider(session)
          .overrideWithValue(GetAutoCompleteInteractor(repository)),
    ]);
    addTearDown(container.dispose);
  }

  setUp(() {
    session = DelegationFixtures.sessionWithBobCapabilities(
      const {},
      myExtraCapabilities: {tmailContactCapabilityIdentifier},
    );
  });

  test('should give the contact name matching the address', () async {
    build([EmailAddress('Bob Builder', DelegationFixtures.bobAddress)]);

    final name = await container.read(contactNameProvider(session, DelegationFixtures.bobAddress).future);

    expect(name, 'Bob Builder');
  });

  test('should query the local part of the address', () async {
    build(const []);

    await container.read(contactNameProvider(session, DelegationFixtures.bobAddress).future);

    expect(repository.patterns.single.word, 'bob');
  });

  test('should give no name when the contact name is only its address', () async {
    build([EmailAddress('BOB@domain.tld', DelegationFixtures.bobAddress)]);

    final name = await container.read(contactNameProvider(session, DelegationFixtures.bobAddress).future);

    expect(name, isNull);
  });

  test('should give the name of a later match when the first match of the address has no name', () async {
    build([
      EmailAddress('', DelegationFixtures.bobAddress),
      EmailAddress('Bob Builder', DelegationFixtures.bobAddress),
    ]);

    final name = await container.read(contactNameProvider(session, DelegationFixtures.bobAddress).future);

    expect(name, 'Bob Builder');
  });

  test('should query a local part shorter than the minimum input length of my account', () async {
    session = _withMinInputLength(session, 3);
    build([EmailAddress('Al', 'al@domain.tld')]);

    final name = await container.read(contactNameProvider(session, 'al@domain.tld').future);

    expect(name, 'Al');
    expect(repository.patterns.single.word, 'al');
  });

  test('should query a short local part when my account states no minimum input length', () async {
    build([EmailAddress('Al', 'al@domain.tld')]);

    final name = await container.read(contactNameProvider(session, 'al@domain.tld').future);

    expect(name, 'Al');
  });

  test('should give the loaded contact name instead of the address', () async {
    build([EmailAddress('Bob Builder', DelegationFixtures.bobAddress)]);
    final provider = contactNameProvider(session, DelegationFixtures.bobAddress);
    container.listen(provider, (_, __) {});
    await container.read(provider.future);

    expect(loadedContactNameOrAddress(container, session, DelegationFixtures.bobAddress), 'Bob Builder');
  });

  test('should give the address without querying when the name is not loaded', () {
    build([EmailAddress('Bob Builder', DelegationFixtures.bobAddress)]);

    expect(loadedContactNameOrAddress(container, session, DelegationFixtures.bobAddress), DelegationFixtures.bobAddress);
    expect(repository.patterns, isEmpty);
  });

  test('should give the address when the loaded lookup found no name', () async {
    build(const []);
    final provider = contactNameProvider(session, DelegationFixtures.bobAddress);
    container.listen(provider, (_, __) {});
    await container.read(provider.future);

    expect(loadedContactNameOrAddress(container, session, DelegationFixtures.bobAddress), DelegationFixtures.bobAddress);
  });

  test('should retry a failed lookup at most twice', () {
    final error = Exception('offline');

    expect(retryContactNameLookup(0, error), isNotNull);
    expect(retryContactNameLookup(1, error), isNotNull);
    expect(retryContactNameLookup(2, error), isNull);
  });

  test('should not retry a programming error', () {
    expect(retryContactNameLookup(0, StateError('bug')), isNull);
  });
}

Session _withMinInputLength(Session session, int minInputLength) {
  final accountId = session.accountId;
  final mine = session.accounts[accountId]!;
  return Session(
    session.capabilities,
    {
      ...session.accounts,
      accountId: Account(mine.name, mine.isPersonal, mine.isReadOnly, {
        ...mine.accountCapabilities,
        tmailContactCapabilityIdentifier: AutocompleteCapability(minInputLength: UnsignedInt(minInputLength)),
      }),
    },
    session.primaryAccounts,
    session.username,
    session.apiUrl,
    session.downloadUrl,
    session.uploadUrl,
    session.eventSourceUrl,
    session.state,
  );
}
