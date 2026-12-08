import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dartz/dartz.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/ended_delegation_cleanup.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/ended_delegation_store.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/cleanup_ended_delegations_state.dart';

class CleanupEndedDelegationsInteractor {
  final EndedDelegationStore _store;

  // Overlapping runs would read the same stored account, delete it twice and count its loss twice.
  Future<void> _lastRun = Future.value();

  // A run must not delete an account that a server session applied while it waited or ran lists again.
  Session? _latestServerSession;

  // Every account a server session lists while a run is active, so a later session omitting it again cannot undo the keep.
  Set<AccountId>? _listedDuringRun;

  CleanupEndedDelegationsInteractor(this._store);

  /// Runs one at a time. Never throws, so a failed run does not block the next one.
  Future<Either<Failure, Success>> execute({
    required Session session,
    required bool fromCache,
  }) {
    // A cached session may omit an account the server lists, so it never replaces the latest server one.
    if (!fromCache) {
      _latestServerSession = session;
      _listedDuringRun?.addAll(session.accounts.keys);
    }
    final run = _lastRun.then((_) => _execute(session: session, fromCache: fromCache));
    _lastRun = run;
    return run;
  }

  Future<Either<Failure, Success>> _execute({
    required Session session,
    required bool fromCache,
  }) async {
    try {
      if (fromCache) {
        return Right(CleanupEndedDelegationsSuccess(
          deletedAccountIds: const [],
          lostCount: 0,
        ));
      }
      final listedDuringRun = _listedDuringRun = <AccountId>{};
      final stored = await _store.storedAccountIds(
        userName: session.username,
        personalAccountId: session.accountId,
      );
      final toDelete = EndedDelegationCleanup.accountsToDelete(
        sessionFromCache: false,
        personalAccountId: session.accountId,
        sessionAccountIds: session.accounts.keys.toSet(),
        storedAccountIds: stored,
      );
      final deleted = <AccountId>[];
      var lost = 0;
      for (final accountId in toDelete) {
        final lostCount = await _deleteEndedAccount(session, accountId, listedDuringRun);
        if (lostCount == null) continue;
        deleted.add(accountId);
        lost += lostCount;
      }
      return Right(CleanupEndedDelegationsSuccess(
        deletedAccountIds: List.unmodifiable(deleted),
        lostCount: lost,
      ));
    } catch (error) {
      return Left(CleanupEndedDelegationsFailure(error));
    } finally {
      _listedDuringRun = null;
    }
  }

  /// What the deleted account loses, or null when it is kept or its delete failed.
  Future<int?> _deleteEndedAccount(
    Session session,
    AccountId accountId,
    Set<AccountId> listedDuringRun,
  ) async {
    try {
      final row = await _store.describe(session.username, accountId);
      if (_isListedAgain(accountId) || listedDuringRun.contains(accountId)) return null;
      await _store.delete(
        userName: session.username,
        personalAccountId: session.accountId,
        accountId: accountId,
        isListedAgain: () => listedDuringRun.contains(accountId),
      );
      return listedDuringRun.contains(accountId) ? null : row.lostCount;
    } catch (error) {
      logWarning(
        'CleanupEndedDelegationsInteractor::execute: '
        'account=$accountId error=$error',
      );
      return null;
    }
  }

  bool _isListedAgain(AccountId accountId) => _latestServerSession?.accounts.containsKey(accountId) ?? false;
}
