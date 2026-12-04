import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox/domain/repository/mailbox_repository.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';

/// Reads the mailboxes from the local cache only, without a server round trip or a cache rewrite.
class GetCachedMailboxesInteractor {
  final MailboxRepository _mailboxRepository;

  GetCachedMailboxesInteractor(this._mailboxRepository);

  Stream<Either<Failure, Success>> execute(Session session, AccountId accountId) async* {
    try {
      yield Right(GetAllMailboxLoading());
      final mailboxes = await _mailboxRepository.getAllMailboxCache(accountId, session.username);
      yield Right(GetAllMailboxSuccess(
        mailboxList: mailboxes.map((mailbox) => mailbox.toPresentationMailbox()).toList(),
        currentMailboxState: null,
      ));
    } catch (e) {
      yield Left(GetAllMailboxFailure(e));
    }
  }
}
