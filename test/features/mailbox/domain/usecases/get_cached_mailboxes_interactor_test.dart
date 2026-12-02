import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/extensions/mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox/domain/repository/mailbox_repository.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/mailbox_fixtures.dart';
import '../../../../fixtures/session_fixtures.dart';

class _CacheOnlyMailboxRepository extends Fake implements MailboxRepository {
  final Future<List<Mailbox>> Function() readCache;
  final List<(AccountId, UserName)> cacheReads = [];

  _CacheOnlyMailboxRepository(this.readCache);

  @override
  Future<List<Mailbox>> getAllMailboxCache(AccountId accountId, UserName userName) {
    cacheReads.add((accountId, userName));
    return readCache();
  }
}

void main() {
  Future<List<Either<Failure, Success>>> execute(MailboxRepository repository) =>
      GetCachedMailboxesInteractor(repository)
          .execute(SessionFixtures.aliceSession, AccountFixtures.aliceAccountId)
          .toList();

  test('should emit loading then the cached mailboxes read for the session user', () async {
    final repository = _CacheOnlyMailboxRepository(
      () async => [MailboxFixtures.inboxMailbox, MailboxFixtures.sentMailbox],
    );

    final states = await execute(repository);

    expect(states, [
      Right<Failure, Success>(GetAllMailboxLoading()),
      Right<Failure, Success>(GetAllMailboxSuccess(
        mailboxList: [
          MailboxFixtures.inboxMailbox.toPresentationMailbox(),
          MailboxFixtures.sentMailbox.toPresentationMailbox(),
        ],
        currentMailboxState: null,
      )),
    ]);
    expect(repository.cacheReads, [(AccountFixtures.aliceAccountId, SessionFixtures.aliceSession.username)]);
  });

  test('should emit a failure when the cache cannot be read', () async {
    final repository = _CacheOnlyMailboxRepository(() async => throw Exception('no cache'));

    final states = await execute(repository);

    expect(states.first, Right<Failure, Success>(GetAllMailboxLoading()));
    expect(states.last.fold((failure) => failure, (_) => null), isA<GetAllMailboxFailure>());
  });
}
