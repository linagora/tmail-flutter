import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_filter_condition.dart';
import 'package:jmap_dart_client/jmap/mail/email/search_snippet/search_snippet.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_email.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_emails_response.dart';
import 'package:tmail_ui_user/features/thread/domain/repository/thread_repository.dart';
import 'package:tmail_ui_user/features/thread/domain/state/search_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/session_fixtures.dart';
import 'search_email_interactor_test.mocks.dart';

@GenerateNiceMocks([MockSpec<ThreadRepository>()])
void main() {
  final threadRepository = MockThreadRepository();
  final searchEmailInteractor = SearchEmailInteractor(threadRepository);

  group('search email interactor test:',
    () => _searchEmailInteractorTests(threadRepository, searchEmailInteractor));
}

SearchEmailsResponse searchResponseFor(SearchEmail match, {Email? anchor}) {
  return SearchEmailsResponse(
    emailList: [if (anchor != null) anchor, match],
    serverEmailCount: 2,
    searchSnippets: match.searchSnippetSubject == null ? null : [
      SearchSnippet(
        emailId: match.id!,
        subject: match.searchSnippetSubject,
        preview: match.searchSnippetPreview,
      ),
    ],
  );
}

void _stubSearchEmails(
  MockThreadRepository repo, {
  SearchEmail? returns,
  Object? throws,
}) {
  final stub = when(repo.searchEmails(
    any,
    any,
    limit: anyNamed('limit'),
    sort: anyNamed('sort'),
    filter: anyNamed('filter'),
    collapseThreads: anyNamed('collapseThreads'),
    properties: anyNamed('properties'),
  ));
  if (throws != null) {
    stub.thenThrow(throws);
  } else {
    stub.thenAnswer((_) async => searchResponseFor(returns!));
  }
}

void _searchEmailInteractorTests(
  MockThreadRepository threadRepository,
  SearchEmailInteractor searchEmailInteractor,
) {
  test(
    'should return list of presentation emails '
    'when threadRepository.searchEmails returns list of emails with search snippets',
    () {
      final searchEmail = SearchEmail(
        id: EmailId(Id('match')),
        searchSnippetSubject: 'searchSnippetSubject',
        searchSnippetPreview: 'searchSnippetPreview',
      );
      _stubSearchEmails(threadRepository, returns: searchEmail);

      final result = searchEmailInteractor.execute(
        SessionFixtures.aliceSession,
        AccountFixtures.aliceAccountId,
        filter: EmailFilterCondition(text: 'test'),
      );

      expect(
        result,
        emitsInOrder([
          Right(SearchingState()),
          Right(SearchEmailSuccess(
            [searchEmail.toPresentationEmail(
              searchSnippetSubject: searchEmail.searchSnippetSubject,
              searchSnippetPreview: searchEmail.searchSnippetPreview,
            )],
            serverEmailCount: 2,
          ))
        ]),
      );
    },
  );

  test(
    'should return list of presentation emails '
    'when threadRepository.searchEmails returns list of emails without search snippets',
    () {
      final searchEmail = SearchEmail(
        id: EmailId(Id('match')),
        searchSnippetSubject: null,
        searchSnippetPreview: null,
      );
      _stubSearchEmails(threadRepository, returns: searchEmail);

      final result = searchEmailInteractor.execute(
        SessionFixtures.aliceSession,
        AccountFixtures.aliceAccountId,
        filter: EmailFilterCondition(text: 'test'),
      );

      expect(
        result,
        emitsInOrder([
          Right(SearchingState()),
          Right(SearchEmailSuccess([searchEmail.toPresentationEmail()], serverEmailCount: 2))
        ]),
      );
    },
  );

  test(
    'should return Failure when threadRepository.searchEmails returns Failure',
    () async {
      final exception = Exception();
      _stubSearchEmails(threadRepository, throws: exception);

      final result = searchEmailInteractor.execute(
        SessionFixtures.aliceSession,
        AccountFixtures.aliceAccountId,
        filter: EmailFilterCondition(text: 'test'),
      ).asBroadcastStream();

      final firstState = await result.first;
      final lastState = await result.last;
      expect(firstState, Right(SearchingState()));
      expect(
        lastState.fold((failure) {
          return failure is SearchEmailFailure
            && failure.exception == exception
            && failure.onRetry is Stream<Either<Failure, Success>>;
        }, (success) => false),
        true,
      );
    },
  );
}
