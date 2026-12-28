import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:mockito/annotations.dart';
import 'package:model/email/presentation_email.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/thread/domain/repository/thread_repository.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';

import '../../../../fixtures/session_fixtures.dart';
import 'get_email_by_id_interactor_test.mocks.dart';

@GenerateNiceMocks([MockSpec<ThreadRepository>(), MockSpec<EmailRepository>()])
void main() {
  final session = SessionFixtures.aliceSession;
  final accountId = AccountId(Id('account-1'));
  final emailId = EmailId(Id('email-1'));
  late MockThreadRepository threadRepository;
  late MockEmailRepository emailRepository;
  late GetEmailByIdInteractor interactor;

  setUp(() {
    threadRepository = MockThreadRepository();
    emailRepository = MockEmailRepository();
    interactor = GetEmailByIdInteractor(threadRepository, emailRepository);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    when(emailRepository.getStoredEmail(any, any, any)).thenAnswer((_) async => Email(id: emailId, subject: 'stored'));
    when(threadRepository.getEmailById(any, any, any, properties: anyNamed('properties')))
        .thenAnswer((_) async => PresentationEmail(id: emailId, subject: 'server'));
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<String?> subjectRead({bool skipCache = false}) async {
    final state = await interactor.execute(session, accountId, emailId, skipCache: skipCache).last;
    return state.fold((_) => null, (success) => (success as GetEmailByIdSuccess).email.subject);
  }

  test('should read the stored email on mobile', () async {
    expect(await subjectRead(), 'stored');
    verifyNever(threadRepository.getEmailById(any, any, any, properties: anyNamed('properties')));
  });

  test('should read the server and not the stored email on mobile WHEN skipCache is true', () async {
    expect(await subjectRead(skipCache: true), 'server');
    verifyNever(emailRepository.getStoredEmail(any, any, any));
  });
}
