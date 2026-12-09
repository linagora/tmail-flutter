import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/caching/clients/account_cache_client.dart';
import 'package:tmail_ui_user/features/login/data/local/account_cache_manager.dart';
import 'package:tmail_ui_user/features/login/data/model/account_cache.dart';

import 'memory_account_cache_client.dart';

void main() {
  late AccountCacheManager accountCacheManager;
  late AccountCacheClient accountCacheClient;

  group('setCurrentAccount for the same accountId', () {
    setUp(() {
      accountCacheClient = MemoryAccountCacheClient();
      accountCacheManager = AccountCacheManager(accountCacheClient);
    });

    test('WHEN cache have no account \n'
      'AND another account is selected \n'
      'THEN cache will have only new account', () async {
      // arrange
      final personalAccount3 = PersonalAccount(
        '834191067',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('username@domain.com'),
      );

      // act
      await accountCacheManager.setCurrentAccount(personalAccount3);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      final result = await accountCacheManager.getCurrentAccount(); 
      expect(result, personalAccount3);
    });

    test('WHEN cache have one selected account \n'
         'AND another account which have same accountId is selected \n'
         'THEN cache will have only new account', () async {
      // arrange
      final account1 = AccountCache(
        '253956617',
        'oidc',
        isSelected: true,
        accountId:
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'username@domain.com',
      );

      final personalAccount3 = PersonalAccount(
        '834191067',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('username@domain.com'),
      );

      accountCacheClient.insertMultipleItem({
        account1.id: account1,
      });

      // act
      await accountCacheManager.setCurrentAccount(personalAccount3);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      final result = await accountCacheManager.getCurrentAccount(); 
      expect(result, personalAccount3);
    });

    test('WHEN cache have two selected account \n'
      'AND another account which have the same accountId is selected \n'
      'THEN cache will have only new account', () async {
      // arrange
      final account1 = AccountCache(
        '253956617',
        'oidc',
        isSelected: true,
        accountId:
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'username@domain.com',
      );
      final account2 = AccountCache(
        '60734964',
        'oidc',
        isSelected: true,
        accountId:
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'username@domain.com',
      );
      final personalAccount3 = PersonalAccount(
        '834191067',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('username@domain.com'),
      );

      accountCacheClient.insertMultipleItem({
        account1.id: account1,
        account2.id: account2,
      });

      // act
      await accountCacheManager.setCurrentAccount(personalAccount3);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      final result = await accountCacheManager.getCurrentAccount(); 
      expect(result, personalAccount3);
    });
  });

  group('setCurrentAccount for different accountId', () {
    setUp(() {
      accountCacheClient = MemoryAccountCacheClient();
      accountCacheManager = AccountCacheManager(accountCacheClient);
    });

    test('WHEN cache have one selected account \n'
         'AND another account is selected \n'
         'THEN cache will update with new selection', () async {
      // arrange
      final account1 = AccountCache(
        '253956617',
        'oidc',
        isSelected: true,
        accountId:
            '5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db05675894262fbc',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'name@domain.com',
      );

      final personalAccount3 = PersonalAccount(
        '834191067',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('username@domain.com'),
      );

      accountCacheClient.insertItem(account1.id, account1);

      // act
      await accountCacheManager.setCurrentAccount(personalAccount3);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 2);

      final oldSelected = await accountCacheClient.getItem(account1.id);
      expect(oldSelected!.isSelected, false);
      
      final newSelected = await accountCacheManager.getCurrentAccount(); 
      expect(newSelected, personalAccount3);
      expect(newSelected.isSelected, true);
    });

    test('WHEN cache have two selected account \n'
      'AND another account is selected \n'
      'THEN cache will update with new selected account', () async {
      // arrange
      final account1 = AccountCache(
        '253956617',
        'oidc',
        isSelected: true,
        accountId:
            'f30ec0b94db05675894262fbc5c2e27ae08b34da40b488644f9517aaf25e8246',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'usernameA@domain.com',
      );
      final account2 = AccountCache(
        '60734964',
        'oidc',
        isSelected: true,
        accountId:
            '4db05675894262fbc5c2e27ae08b34da40b48f30ec0b98644f9517aaf25e8246',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'usernameB@domain.com',
      );
      final personalAccount3 = PersonalAccount(
        '834191067',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            '5675894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('usernameC@domain.com'),
      );

      accountCacheClient.insertMultipleItem({
        account1.id: account1,
        account2.id: account2,
      });

      // act
      await accountCacheManager.setCurrentAccount(personalAccount3);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 3);

      final oldOne = await accountCacheClient.getItem(account1.id);
      expect(oldOne!.isSelected, false);

      final oldTwo = await accountCacheClient.getItem(account2.id);
      expect(oldTwo!.isSelected, false);

      final newSelected = await accountCacheManager.getCurrentAccount();
      expect(newSelected, personalAccount3);
      expect(newSelected.isSelected, true);
    });
  });

  group('setCurrentAccount prune logic', () {
    setUp(() {
      accountCacheClient = MemoryAccountCacheClient();
      accountCacheManager = AccountCacheManager(accountCacheClient);
    });

    test('WHEN a stored account has the SAME accountId but a different hash id \n'
        '(token refresh changed the id) \n'
        'THEN the stale version is REMOVED, leaving only the new account', () async {
      const sharedAccountId =
          'ae08b34da40b48f30ec0b94db05675894262fbc5c2e278644f9517aaf25e8246';
      final staleVersion = AccountCache(
        'old-hash',
        'oidc',
        isSelected: true,
        accountId: sharedAccountId,
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'username@domain.com',
      );
      final refreshedAccount = PersonalAccount(
        'new-hash',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(sharedAccountId)),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('username@domain.com'),
      );
      await accountCacheClient.insertItem(staleVersion.id, staleVersion);

      // act
      await accountCacheManager.setCurrentAccount(refreshedAccount);

      // assert — old hash gone, only the new one remains and is selected
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      expect(await accountCacheClient.getItem('old-hash'), isNull);
      final current = await accountCacheManager.getCurrentAccount();
      expect(current.id, 'new-hash');
      expect(current.isSelected, true);
    });

    test('WHEN the box has duplicate entries for one accountId \n'
        'THEN setting a different account collapses the duplicates \n'
        'AND keeps exactly one selected account', () async {
      const duplicatedAccountId =
          'f30ec0b94db05675894262fbc5c2e27ae08b34da40b488644f9517aaf25e8246';
      final dup1 = AccountCache(
        'dup-1',
        'oidc',
        isSelected: true,
        accountId: duplicatedAccountId,
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'dup@domain.com',
      );
      final dup2 = AccountCache(
        'dup-2',
        'oidc',
        isSelected: true,
        accountId: duplicatedAccountId,
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'dup@domain.com',
      );
      final newAccount = PersonalAccount(
        'new-hash',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
            '5675894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('new@domain.com'),
      );
      await accountCacheClient.insertMultipleItem({
        dup1.id: dup1,
        dup2.id: dup2,
      });

      // act
      await accountCacheManager.setCurrentAccount(newAccount);

      // assert — duplicates collapsed to one (unselected) + new (selected)
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 2);
      expect(allAccounts.where((account) => account.isSelected).length, 1);
      final current = await accountCacheManager.getCurrentAccount();
      expect(current.id, 'new-hash');
    });

    test('WHEN re-selecting the account that is already stored \n'
        '(same id, same accountId) \n'
        'THEN the box still holds exactly that one selected account', () async {
      const accountId =
          'aaaa894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0';
      final existing = AccountCache(
        'same-hash',
        'oidc',
        isSelected: true,
        accountId: accountId,
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'self@domain.com',
      );
      final reselect = PersonalAccount(
        'same-hash',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(accountId)),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('self@domain.com'),
      );
      await accountCacheClient.insertItem(existing.id, existing);

      // act
      await accountCacheManager.setCurrentAccount(reselect);

      // assert — idempotent: one selected account, not pruned to empty
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      final current = await accountCacheManager.getCurrentAccount();
      expect(current.id, 'same-hash');
      expect(current.isSelected, true);
    });

    test('WHEN a stored basic-auth account has the SAME id and an accountId \n'
        'AND the same user signs in again with basic auth (no accountId yet) \n'
        'THEN the new account replaces it and stays selected', () async {
      final previousSession = AccountCache(
        'basic@domain.com',
        'basic',
        isSelected: true,
        accountId:
          'bbbb894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0',
        apiUrl: 'https://jmap.domain.com/jmap',
        userName: 'basic@domain.com',
      );
      final basicRelogin = PersonalAccount(
        'basic@domain.com',
        AuthenticationType.basic,
        isSelected: true,
      );
      await accountCacheClient.insertItem(previousSession.id, previousSession);

      // act
      await accountCacheManager.setCurrentAccount(basicRelogin);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      final current = await accountCacheManager.getCurrentAccount();
      expect(current.id, 'basic@domain.com');
      expect(current.isSelected, true);
      expect(current.accountId, isNull);
    });

    test('WHEN the same basic-auth user signs in again \n'
        'AND the cache also holds another user account \n'
        'THEN the other account is kept unselected', () async {
      final previousSession = AccountCache(
        'basic@domain.com',
        'basic',
        isSelected: true,
        accountId:
          'bbbb894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0',
        apiUrl: 'https://jmap.domain.com/jmap',
        userName: 'basic@domain.com',
      );
      final otherUser = AccountCache(
        'other-hash',
        'oidc',
        isSelected: false,
        accountId:
          'cccc894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0',
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: 'other@domain.com',
      );
      await accountCacheClient.insertMultipleItem({
        previousSession.id: previousSession,
        otherUser.id: otherUser,
      });

      // act
      await accountCacheManager.setCurrentAccount(PersonalAccount(
        'basic@domain.com',
        AuthenticationType.basic,
        isSelected: true,
      ));

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 2);
      expect(allAccounts.where((account) => account.isSelected).length, 1);
      final current = await accountCacheManager.getCurrentAccount();
      expect(current.id, 'basic@domain.com');
      final keptOther = await accountCacheClient.getItem('other-hash');
      expect(keptOther?.isSelected, false);
    });

    test('WHEN the same basic-auth user signs in again several times \n'
        'AND each sign-in is followed by the session update that stores the accountId \n'
        'THEN every reload finds that user selected with its accountId \n'
        'AND the other user account is kept unselected', () async {
      final accountId = AccountId(Id(
        'bbbb894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0'));
      final otherUser = PersonalAccount(
        'other-hash',
        AuthenticationType.oidc,
        isSelected: true,
        accountId: AccountId(Id(
          'cccc894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0')),
        apiUrl: 'https://jmap.domain.com/oidc/jmap',
        userName: UserName('other@domain.com'),
      );
      await accountCacheManager.setCurrentAccount(otherUser);

      for (var signIn = 1; signIn <= 3; signIn++) {
        // act: basic-auth sign-in, row id = username, no accountId yet
        await accountCacheManager.setCurrentAccount(PersonalAccount(
          'basic@domain.com',
          AuthenticationType.basic,
          isSelected: true,
        ));

        // act: session update stores the accountId on the current account
        final signedIn = await accountCacheManager.getCurrentAccount();
        expect(signedIn.id, 'basic@domain.com', reason: 'sign-in $signIn');
        await accountCacheManager.setCurrentAccount(PersonalAccount(
          signedIn.id,
          signedIn.authenticationType,
          isSelected: true,
          accountId: accountId,
          apiUrl: 'https://jmap.domain.com/jmap',
          userName: UserName('basic@domain.com'),
        ));

        // assert: what a page reload reads
        final reloaded = await accountCacheManager.getCurrentAccount();
        expect(reloaded.id, 'basic@domain.com', reason: 'sign-in $signIn');
        expect(reloaded.accountId, accountId, reason: 'sign-in $signIn');
        final allAccounts = await accountCacheClient.getAll();
        expect(allAccounts.length, 2, reason: 'sign-in $signIn');
        expect(
          allAccounts.where((account) => account.isSelected).length,
          1,
          reason: 'sign-in $signIn',
        );
        final keptOther = await accountCacheClient.getItem('other-hash');
        expect(keptOther?.isSelected, false, reason: 'sign-in $signIn');
      }
    });

    test('WHEN a stored account has the SAME id but a DIFFERENT accountId \n'
        'AND the new account already carries its accountId \n'
        'THEN the new account replaces it and stays selected', () async {
      final previous = AccountCache(
        'basic@domain.com',
        'basic',
        isSelected: true,
        accountId:
          'dddd894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0',
        apiUrl: 'https://old.domain.com/jmap',
        userName: 'basic@domain.com',
      );
      await accountCacheClient.insertItem(previous.id, previous);
      final newAccount = PersonalAccount(
        'basic@domain.com',
        AuthenticationType.basic,
        isSelected: true,
        accountId: AccountId(Id(
          'eeee894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0')),
        apiUrl: 'https://new.domain.com/jmap',
        userName: UserName('basic@domain.com'),
      );

      // act
      await accountCacheManager.setCurrentAccount(newAccount);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      expect(await accountCacheManager.getCurrentAccount(), newAccount);
    });

    test('WHEN the session update stores the accountId right after the first sign-in \n'
        '(the stored row has the SAME id and no accountId yet) \n'
        'THEN the stored row gets the accountId, apiUrl and userName', () async {
      await accountCacheManager.setCurrentAccount(PersonalAccount(
        'basic@domain.com',
        AuthenticationType.basic,
        isSelected: true,
      ));
      final updated = PersonalAccount(
        'basic@domain.com',
        AuthenticationType.basic,
        isSelected: true,
        accountId: AccountId(Id(
          'bbbb894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0')),
        apiUrl: 'https://jmap.domain.com/jmap',
        userName: UserName('basic@domain.com'),
      );

      // act
      await accountCacheManager.setCurrentAccount(updated);

      // assert
      final allAccounts = await accountCacheClient.getAll();
      expect(allAccounts.length, 1);
      expect(await accountCacheManager.getCurrentAccount(), updated);
    });

    for (final basicRowFirst in [true, false]) {
      test('WHEN the cache holds an old basic-auth row AND an old OIDC row of the same user '
          '(${basicRowFirst ? 'basic' : 'OIDC'} row stored first) \n'
          'AND the user signs in again with basic auth, then the session update runs \n'
          'THEN only the new basic-auth row is left, selected', () async {
        const sharedAccountId =
          'bbbb894262fbc5c2e278644f9517aaf25e8246ae08b34da40b48f30ec0b94db0';
        final oldBasic = AccountCache(
          'basic@domain.com',
          'basic',
          isSelected: true,
          accountId: sharedAccountId,
          apiUrl: 'https://jmap.domain.com/jmap',
          userName: 'basic@domain.com',
        );
        final oldOidc = AccountCache(
          'oidc-hash',
          'oidc',
          isSelected: false,
          accountId: sharedAccountId,
          apiUrl: 'https://jmap.domain.com/oidc/jmap',
          userName: 'basic@domain.com',
        );
        await accountCacheClient.insertMultipleItem(basicRowFirst
          ? {oldBasic.id: oldBasic, oldOidc.id: oldOidc}
          : {oldOidc.id: oldOidc, oldBasic.id: oldBasic});

        // act: sign-in
        await accountCacheManager.setCurrentAccount(PersonalAccount(
          'basic@domain.com',
          AuthenticationType.basic,
          isSelected: true,
        ));
        expect((await accountCacheManager.getCurrentAccount()).id,
          'basic@domain.com');

        // act: session update
        final updated = PersonalAccount(
          'basic@domain.com',
          AuthenticationType.basic,
          isSelected: true,
          accountId: AccountId(Id(sharedAccountId)),
          apiUrl: 'https://jmap.domain.com/jmap',
          userName: UserName('basic@domain.com'),
        );
        await accountCacheManager.setCurrentAccount(updated);

        // assert
        final allAccounts = await accountCacheClient.getAll();
        expect(allAccounts.length, 1);
        expect(await accountCacheManager.getCurrentAccount(), updated);
      });
    }
  });

  group('setCurrentAccount invariants over random sign-in sequences', () {
    // Two users. Each sign-in uses basic auth (id = username) or OIDC
    // (id = one of a few token hashes), with or without the accountId,
    // and is sometimes followed by the session update that stores it.
    PersonalAccount account(int user, bool basic, int hash, bool withAccountId) {
      return PersonalAccount(
        basic ? 'user$user@domain.com' : 'user$user-hash-$hash',
        basic ? AuthenticationType.basic : AuthenticationType.oidc,
        isSelected: true,
        accountId: withAccountId ? AccountId(Id('account-id-$user')) : null,
        apiUrl: withAccountId ? 'https://jmap.domain.com/jmap' : null,
        userName: withAccountId ? UserName('user$user@domain.com') : null,
      );
    }

    Future<void> setAndCheck(
      AccountCacheManager manager,
      AccountCacheClient client,
      int user,
      PersonalAccount newAccount,
      String step,
    ) async {
      // A sign-in without accountId may drop the user's own stale rows,
      // never the rows of the other user.
      final before = await client.getAll();
      final otherAccountIdsBefore = before
        .map((row) => row.accountId)
        .nonNulls
        .where((id) => id != 'account-id-$user')
        .toSet();

      await manager.setCurrentAccount(newAccount);

      final after = await client.getAll();
      final selected = after.where((row) => row.isSelected).toList();
      expect(selected.length, 1, reason: '$step: exactly one selected row');
      expect(await manager.getCurrentAccount(), newAccount,
        reason: '$step: selected row is the account just set');
      final accountIds = after.map((row) => row.accountId).nonNulls.toList();
      expect(accountIds.length, accountIds.toSet().length,
        reason: '$step: no two rows share an accountId');
      final ids = after.map((row) => row.id).toList();
      expect(ids.length, ids.toSet().length, reason: '$step: unique ids');
      expect(accountIds.toSet().containsAll(otherAccountIdsBefore), true,
        reason: '$step: other users with an accountId are kept');
    }

    for (final seed in [5232, 1, 42]) {
      test('WHEN 200 random sign-ins run (seed $seed) \n'
          'THEN after each one exactly the new account is selected, '
          'accountIds stay unique and other users are kept', () async {
        final client = MemoryAccountCacheClient();
        final manager = AccountCacheManager(client);
        final random = Random(seed);

        for (var i = 0; i < 200; i++) {
          final user = random.nextInt(2);
          final basic = random.nextBool();
          final hash = random.nextInt(3);
          final signIn = account(user, basic, hash, random.nextBool());
          await setAndCheck(manager, client, user, signIn, 'step $i sign-in $signIn');

          if (signIn.accountId == null || random.nextBool()) {
            final update = account(user, basic, hash, true);
            await setAndCheck(manager, client, user, update, 'step $i update $update');
          }
        }
      });
    }
  });
}
