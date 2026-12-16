import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final session = DelegationFixtures.session();

  group('ActiveAccount.personal', () {
    final account = ActiveAccount.personal(session);

    test('shows my own account', () {
      expect(account.accountId, DelegationFixtures.aliceAccountId);
      expect(account.personalAccountId, DelegationFixtures.aliceAccountId);
      expect(account.isDelegated, isFalse);
    });

    test('has my address as the owner address', () {
      expect(account.ownerEmailAddress, DelegationFixtures.aliceAddress);
    });

    test('checks capabilities on my own account', () {
      expect(account.supportsCapability(DelegationFixtures.personalOnlyCapability), isTrue);
      expect(account.supportsCapability(DelegationFixtures.delegatedOnlyCapability), isFalse);
    });
  });

  group('ActiveAccount.delegated', () {
    final account = ActiveAccount.delegated(session, DelegationFixtures.bobAccountId);

    test('shows the delegated account and keeps my own account as personal', () {
      expect(account.accountId, DelegationFixtures.bobAccountId);
      expect(account.personalAccountId, DelegationFixtures.aliceAccountId);
      expect(account.isDelegated, isTrue);
    });

    test('has the owner address from the session account name', () {
      expect(account.ownerEmailAddress, DelegationFixtures.bobAddress);
    });

    test('checks capabilities on the delegated account, not on my own', () {
      expect(account.supportsCapability(DelegationFixtures.delegatedOnlyCapability), isTrue);
      expect(account.supportsCapability(DelegationFixtures.personalOnlyCapability), isFalse);
    });

    test('ignores a capability the session lists but the delegated account does not', () {
      expect(session.capabilities, contains(DelegationFixtures.personalOnlyCapability));
      expect(account.supportsCapability(DelegationFixtures.personalOnlyCapability), isFalse);
    });

    test('cannot be built for an account the session does not list as delegated', () {
      expect(
        () => ActiveAccount.delegated(session, DelegationFixtures.unknownAccountId),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ActiveAccount.delegated(session, DelegationFixtures.aliceAccountId),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('writerEmailAddress', () {
    test('is my username WHEN it is an address', () {
      expect(ActiveAccount.delegated(session, DelegationFixtures.bobAccountId).writerEmailAddress, DelegationFixtures.aliceAddress);
    });

    test('is the address of my own account WHEN my username is not an address', () {
      final mailbox = ActiveAccount.delegated(DelegationFixtures.session(username: 'alice'), DelegationFixtures.bobAccountId);

      expect(mailbox.writerEmailAddress, DelegationFixtures.aliceAddress);
    });

    test('falls back to my username WHEN no address of mine is known', () {
      final base = DelegationFixtures.session(username: 'alice');
      final mine = base.accounts[DelegationFixtures.aliceAccountId]!;
      final nameless = Session(
        base.capabilities,
        {
          ...base.accounts,
          DelegationFixtures.aliceAccountId: Account(AccountName('alice'), mine.isPersonal, mine.isReadOnly, mine.accountCapabilities),
        },
        base.primaryAccounts,
        UserName('alice'),
        base.apiUrl,
        base.downloadUrl,
        base.uploadUrl,
        base.eventSourceUrl,
        base.state,
      );

      expect(ActiveAccount.delegated(nameless, DelegationFixtures.bobAccountId).writerEmailAddress, 'alice');
    });
  });

  group('equality', () {
    test('is equal for the same session and account', () {
      expect(
        ActiveAccount.delegated(session, DelegationFixtures.bobAccountId),
        ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
      );
    });

    test('is not equal for another account of the same session', () {
      expect(
        ActiveAccount.delegated(session, DelegationFixtures.bobAccountId),
        isNot(ActiveAccount.delegated(session, DelegationFixtures.carolAccountId)),
      );
    });

    test('is not equal for the same account of another session', () {
      expect(
        ActiveAccount.personal(session),
        isNot(ActiveAccount.personal(DelegationFixtures.session(state: 'state-2'))),
      );
    });
  });
}
