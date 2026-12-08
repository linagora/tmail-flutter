import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/ended_delegation_cleanup.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/ended_delegation_store.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/cleanup_ended_delegations_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/cleanup_ended_delegations_interactor.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  final mine = DelegationFixtures.aliceAccountId;
  final bob = DelegationFixtures.bobAccountId;
  final gone = DelegationFixtures.unknownAccountId;

  CleanupEndedDelegationsSuccess expectCleanupSuccess(dynamic result) {
    final success = result.getOrElse(() => throw StateError('failure'));
    expect(success, isA<CleanupEndedDelegationsSuccess>());
    return success as CleanupEndedDelegationsSuccess;
  }

  void expectNoCleanup(
    CleanupEndedDelegationsSuccess cleaned,
    _Store store,
  ) {
    expect(cleaned.deletedAccountIds, isEmpty);
    expect(cleaned.lostCount, 0);
    expect(store.deleted, isEmpty);
  }

  group('CleanupEndedDelegationsInteractor', () {
    test('a cached session does not read or delete local data', () async {
      final store = _Store()..readsThrow = true;
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(),
        fromCache: true,
      );

      expectNoCleanup(expectCleanupSuccess(result), store);
    });

    test('deletes an account the session no longer lists and counts what is lost', () async {
      final store = _Store()
        ..stored.addAll({mine, bob, gone})
        ..rows[gone] = StoredDelegatedAccount(
          accountId: gone,
          unsentCount: 2,
          draftCount: 1,
        );
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(listsCarol: false),
        fromCache: false,
      );

      final cleaned = expectCleanupSuccess(result);
      expect(cleaned.deletedAccountIds, [gone]);
      expect(cleaned.lostCount, 3);
      expect(store.deleted, [gone]);
      expect(store.personalAccountIds, [mine]);
    });

    test('runs overlapping calls one after another, so an ended account is deleted and counted once', () async {
      final store = _Store()
        ..stored.addAll({mine, gone})
        ..rows[gone] = StoredDelegatedAccount(accountId: gone, unsentCount: 1, draftCount: 1);
      final interactor = CleanupEndedDelegationsInteractor(store);
      final session = DelegationFixtures.session(listsCarol: false);

      final results = await Future.wait([
        interactor.execute(session: session, fromCache: false),
        interactor.execute(session: session, fromCache: false),
      ]);

      expect(results.map((result) => expectCleanupSuccess(result).lostCount), [2, 0]);
      expect(store.deleted, [gone]);
    });

    test('a queued run checks the latest session, so an account granted while it waits keeps its data', () async {
      final carol = DelegationFixtures.carolAccountId;
      final store = _Store()..stored.addAll({mine, carol});
      final interactor = CleanupEndedDelegationsInteractor(store);

      final results = await Future.wait([
        interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: false),
        interactor.execute(session: DelegationFixtures.session(), fromCache: false),
      ]);

      expect(results.map((result) => expectCleanupSuccess(result).lostCount), [0, 0]);
      expect(store.deleted, isEmpty);
    });

    test('a queued run SHOULD NOT take a later cached session that omits an account the server lists', () async {
      final carol = DelegationFixtures.carolAccountId;
      final store = _Store()..stored.addAll({mine, carol});
      final interactor = CleanupEndedDelegationsInteractor(store);

      await Future.wait([
        interactor.execute(session: DelegationFixtures.session(), fromCache: false),
        interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: true),
      ]);

      expect(store.deleted, isEmpty);
    });

    test('a running cleanup SHOULD NOT delete an account a server session applied meanwhile lists again', () async {
      final carol = DelegationFixtures.carolAccountId;
      final store = _Store()
        ..stored.addAll({mine, carol})
        ..describeGate = Completer<void>();
      final interactor = CleanupEndedDelegationsInteractor(store);

      final firstRun = interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: false);
      await pumpEventQueue();
      final secondRun = interactor.execute(session: DelegationFixtures.session(), fromCache: false);
      store.describeGate!.complete();
      await Future.wait([firstRun, secondRun]);

      expect(store.deleted, isEmpty);
    });

    for (final (meanwhile, carolListedBySessions) in <(String, List<bool>)>[
      ('lists again', [true]),
      ('lists again, even if a later one omits it again', [true, false]),
    ]) {
      test('a running delete keeps and does not count what a server session applied meanwhile $meanwhile', () async {
        final carol = DelegationFixtures.carolAccountId;
        final store = _Store()
          ..stored.addAll({mine, carol})
          ..rows[carol] = StoredDelegatedAccount(accountId: carol, unsentCount: 1, draftCount: 1)
          ..deleteGate = Completer<void>();
        final interactor = CleanupEndedDelegationsInteractor(store);

        final firstRun = interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: false);
        await pumpEventQueue();
        final laterRuns = [
          for (final listsCarol in carolListedBySessions)
            interactor.execute(session: DelegationFixtures.session(listsCarol: listsCarol), fromCache: false),
        ];
        store.deleteGate!.complete();
        final firstCleanup = expectCleanupSuccess(await firstRun);
        await Future.wait(laterRuns);

        expect(store.listedAgainBeforeSnapshotDelete, isTrue);
        expect(firstCleanup.deletedAccountIds, isEmpty);
        expect(firstCleanup.lostCount, 0);
      });
    }

    for (final (whileItIs, otherEndedAccounts, gatesDelete) in <(String, Set<AccountId>, bool)>[
      ('reads what the account loses', {}, false),
      ('deletes an earlier ended account', {gone}, true),
    ]) {
      test('a cleanup keeps an account a server session lists again while it $whileItIs, even if a later one omits it again', () async {
        final carol = DelegationFixtures.carolAccountId;
        final gate = Completer<void>();
        final store = _Store()
          ..stored.addAll({...otherEndedAccounts, carol})
          ..rows[carol] = StoredDelegatedAccount(accountId: carol, unsentCount: 1, draftCount: 1);
        if (gatesDelete) {
          store.deleteGate = gate;
        } else {
          store.describeGate = gate;
        }
        final interactor = CleanupEndedDelegationsInteractor(store);

        final firstRun = interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: false);
        await pumpEventQueue();
        final laterRuns = [
          interactor.execute(session: DelegationFixtures.session(), fromCache: false),
          interactor.execute(session: DelegationFixtures.session(listsCarol: false), fromCache: false),
        ];
        gate.complete();
        final firstCleanup = expectCleanupSuccess(await firstRun);
        await Future.wait(laterRuns);

        expect(firstCleanup.deletedAccountIds, otherEndedAccounts.toList());
        expect(firstCleanup.lostCount, 0);
      });
    }

    test('does not delete an account whose lost-item count fails', () async {
      final store = _Store()
        ..stored.add(gone)
        ..failDescribe.add(gone);
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(listsCarol: false),
        fromCache: false,
      );

      expectNoCleanup(expectCleanupSuccess(result), store);
    });

    test('keeps going when one account fails and still reports the others', () async {
      final carol = DelegationFixtures.carolAccountId;
      final store = _Store()
        ..stored.addAll({gone, carol})
        ..failDelete.add(gone)
        ..rows[gone] = StoredDelegatedAccount(
          accountId: gone,
          unsentCount: 5,
          draftCount: 0,
        )
        ..rows[carol] = StoredDelegatedAccount(
          accountId: carol,
          unsentCount: 0,
          draftCount: 4,
        );
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(listsBob: false, listsCarol: false),
        fromCache: false,
      );

      final cleaned = expectCleanupSuccess(result);
      expect(cleaned.deletedAccountIds, contains(carol));
      expect(cleaned.deletedAccountIds, isNot(contains(gone)));
      // gone has 5 unsent items but delete failed, so only carol's 4 count.
      expect(cleaned.lostCount, 4);
    });

    test('an online session that still lists every stored account deletes nothing', () async {
      final store = _Store()..stored.addAll({mine, bob});
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(),
        fromCache: false,
      );

      expectNoCleanup(expectCleanupSuccess(result), store);
      expect(store.described, isEmpty);
    });

    test('a failed read of the stored accounts returns a failure and deletes nothing', () async {
      final store = _Store()
        ..stored.add(gone)
        ..readsThrow = true;
      final result = await CleanupEndedDelegationsInteractor(store).execute(
        session: DelegationFixtures.session(listsCarol: false),
        fromCache: false,
      );

      expect(
        result.fold((failure) => failure, (success) => success),
        isA<CleanupEndedDelegationsFailure>(),
      );
      expect(store.deleted, isEmpty);
    });
  });
}

class _Store implements EndedDelegationStore {
  final stored = <AccountId>{};
  final rows = <AccountId, StoredDelegatedAccount>{};
  final deleted = <AccountId>[];
  final described = <AccountId>[];
  final personalAccountIds = <AccountId>[];
  final failDelete = <AccountId>{};
  final failDescribe = <AccountId>{};
  bool readsThrow = false;
  Completer<void>? describeGate;
  Completer<void>? deleteGate;
  bool? listedAgainBeforeSnapshotDelete;

  @override
  Future<Set<AccountId>> storedAccountIds({
    required UserName userName,
    required AccountId personalAccountId,
  }) async {
    if (readsThrow) throw StateError('read');
    return stored;
  }

  @override
  Future<StoredDelegatedAccount> describe(UserName userName, AccountId accountId) async {
    described.add(accountId);
    await describeGate?.future;
    if (failDescribe.contains(accountId)) throw StateError('describe');
    return rows[accountId] ??
        StoredDelegatedAccount(accountId: accountId, unsentCount: 0, draftCount: 0);
  }

  @override
  Future<void> delete({
    required UserName userName,
    required AccountId personalAccountId,
    required AccountId accountId,
    AccountListedAgain? isListedAgain,
  }) async {
    personalAccountIds.add(personalAccountId);
    if (failDelete.contains(accountId)) throw StateError('delete');
    await deleteGate?.future;
    listedAgainBeforeSnapshotDelete ??= isListedAgain?.call();
    if (listedAgainBeforeSnapshotDelete ?? false) return;
    deleted.add(accountId);
    stored.remove(accountId);
  }

  @override
  Future<void> removeDelegatedComposerSnapshots({
    required UserName userName,
    required AccountId personalAccountId,
  }) async {}
}
