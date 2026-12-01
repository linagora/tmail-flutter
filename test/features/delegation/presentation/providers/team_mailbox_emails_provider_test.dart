import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/mailbox/domain/repository/mailbox_repository.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_all_mailbox_interactor.dart';

import '../../../../fixtures/delegation_fixtures.dart';

class _FakeGetAllMailboxInteractor extends GetAllMailboxInteractor {
  final List<Either<Failure, Success>> results;

  _FakeGetAllMailboxInteractor(this.results) : super(_UnusedMailboxRepository());

  @override
  Stream<Either<Failure, Success>> execute(Session session, AccountId accountId, {Properties? properties}) =>
      Stream.fromIterable(results);
}

class _UnusedMailboxRepository implements MailboxRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final teamRoot = PresentationMailbox(
    MailboxId(Id('team')),
    namespace: Namespace('TeamMailbox[Team@Domain.tld]'),
  );
  final teamInbox = PresentationMailbox(
    MailboxId(Id('team-inbox')),
    parentId: MailboxId(Id('team')),
    namespace: Namespace('TeamMailbox[Team@Domain.tld]'),
  );
  final sharedFolder = PresentationMailbox(
    MailboxId(Id('shared')),
    namespace: Namespace('Delegated[bob@domain.tld]'),
  );
  final personalInbox = PresentationMailbox(MailboxId(Id('inbox')));

  Either<Failure, Success> loaded(List<PresentationMailbox> mailboxes) =>
      Right(GetAllMailboxSuccess(mailboxList: mailboxes, currentMailboxState: null));

  Future<Set<String>> readEmails() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container.read(teamMailboxEmailsProvider(DelegationFixtures.session()).future);
  }

  tearDown(Get.reset);

  test('should return the lowercased address of each team mailbox root only', () async {
    Get.put<GetAllMailboxInteractor>(_FakeGetAllMailboxInteractor([
      loaded([teamRoot, teamInbox, sharedFolder, personalInbox]),
    ]));

    expect(await readEmails(), {'team@domain.tld'});
  });

  test('should keep the cached list when the network read fails after it', () async {
    Get.put<GetAllMailboxInteractor>(_FakeGetAllMailboxInteractor([
      loaded([teamRoot]),
      Left(GetAllMailboxFailure(Exception('offline'))),
    ]));

    expect(await readEmails(), {'team@domain.tld'});
  });

  test('should return nothing when the mailboxes cannot be read', () async {
    Get.put<GetAllMailboxInteractor>(_FakeGetAllMailboxInteractor([
      Left(GetAllMailboxFailure(Exception('offline'))),
    ]));

    expect(await readEmails(), isEmpty);
  });

  test('should return nothing when the mailbox interactor is not registered', () async {
    expect(await readEmails(), isEmpty);
  });
}
