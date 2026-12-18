import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/set_method_exception.dart';
import 'package:tmail_ui_user/features/email/domain/exceptions/email_exceptions.dart';
import 'package:tmail_ui_user/features/email/domain/repository/email_repository.dart';
import 'package:tmail_ui_user/features/email/domain/state/labels/add_list_label_to_list_email_state.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/labels/add_list_label_to_list_emails_interactor.dart';
import 'package:tmail_ui_user/features/labels/domain/exceptions/label_exceptions.dart';
import 'package:tmail_ui_user/features/labels/domain/model/add_list_labels_to_list_emails_params.dart';

import '../../../../../fixtures/delegation_fixtures.dart';
import 'add_list_label_to_list_emails_interactor_test.mocks.dart';

@GenerateNiceMocks([MockSpec<EmailRepository>()])
void main() {
  final session = DelegationFixtures.session();
  final accountId = DelegationFixtures.aliceAccountId;
  final firstEmailId = EmailId(Id('email-1'));
  final secondEmailId = EmailId(Id('email-2'));
  final workKeyword = KeyWordIdentifier('work');
  final workLabel = Label(id: Id('label-1'), keyword: workKeyword, displayName: 'Work');
  final drLabel = Label(id: Id('label-2'), keyword: KeyWordIdentifier('dr'), displayName: 'Restricted');

  late MockEmailRepository emailRepository;
  late AddListLabelToListEmailsInteractor interactor;

  setUp(() {
    emailRepository = MockEmailRepository();
    interactor = AddListLabelToListEmailsInteractor(emailRepository);
  });

  AddListLabelsToListEmailsParams paramsWith({
    List<Label>? labels,
    List<EmailId>? emailIds,
  }) =>
      AddListLabelsToListEmailsParams(
        labels: labels ?? [workLabel],
        emailIds: emailIds ?? [firstEmailId, secondEmailId],
        onSync: (_, __, {bool shouldRemove = false}) {},
      );

  void stubResult(List<EmailId> emailIdsSuccess, [Map<Id, SetError> mapErrors = const {}]) {
    when(emailRepository.addListLabelToListEmail(any, any, any, any)).thenAnswer(
      (_) async => (emailIdsSuccess: emailIdsSuccess, mapErrors: mapErrors),
    );
  }

  Future<List<Either<Failure, Success>>> run(AddListLabelsToListEmailsParams params) =>
      interactor.execute(session, accountId, params).toList();

  Object? failureException(Either<Failure, Success> state) => state.fold(
        (failure) => (failure as AddListLabelsToListEmailsFailure).exception,
        (_) => null,
      );

  group('AddListLabelToListEmailsInteractor::execute', () {
    test('should fail without writing when only the restricted distribution label is selected', () async {
      final states = await run(paramsWith(labels: [drLabel]));

      expect(states, hasLength(1));
      expect(failureException(states.single), isA<LabelKeywordIsNull>());
      verifyNever(emailRepository.addListLabelToListEmail(any, any, any, any));
    });

    test('should fail without writing when no label is selected', () async {
      final states = await run(paramsWith(labels: []));

      expect(failureException(states.single), isA<LabelKeywordIsNull>());
      verifyNever(emailRepository.addListLabelToListEmail(any, any, any, any));
    });

    test('should fail without writing when no email is selected', () async {
      final states = await run(paramsWith(emailIds: []));

      expect(failureException(states.single), isA<EmailIdsSuccessIsEmptyException>());
      verifyNever(emailRepository.addListLabelToListEmail(any, any, any, any));
    });

    test('should write only the ordinary labels and succeed when every email is updated', () async {
      stubResult([firstEmailId, secondEmailId]);

      final states = await run(paramsWith(labels: [drLabel, workLabel]));

      expect(states.first, Right(AddingListLabelsToListEmails()));
      final success = states.last.getOrElse(() => throw StateError('no success'));
      expect(success, isA<AddListLabelsToListEmailsSuccess>());
      expect((success as AddListLabelsToListEmailsSuccess).labelDisplays, ['Work']);
      verify(emailRepository.addListLabelToListEmail(
        session,
        accountId,
        [firstEmailId, secondEmailId],
        [workKeyword],
      )).called(1);
    });

    test('should report a partial failure when only some emails are updated', () async {
      stubResult([firstEmailId]);

      final states = await run(paramsWith());

      expect(
        states.last.getOrElse(() => throw StateError('no success')),
        isA<AddListLabelsToListEmailsHasSomeFailure>(),
      );
    });

    test('should fail with the set errors when no email is updated', () async {
      stubResult([], {Id('email-1'): SetError(SetError.notFound)});

      final states = await run(paramsWith());

      expect(failureException(states.last), isA<SetMethodException>());
    });

    test('should fail with an empty result error when no email is updated and no error is given', () async {
      stubResult([]);

      final states = await run(paramsWith());

      expect(failureException(states.last), isA<EmailIdsSuccessIsEmptyException>());
    });

    test('should fail with the thrown error when the write throws', () async {
      final error = Exception('write failed');
      when(emailRepository.addListLabelToListEmail(any, any, any, any)).thenThrow(error);

      final states = await run(paramsWith());

      expect(failureException(states.last), error);
    });
  });
}
