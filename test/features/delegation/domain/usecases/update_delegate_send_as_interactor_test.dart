import 'package:dartz/dartz.dart';
import 'package:delegation/model/delegate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/delegation/domain/exceptions/delegate_send_as_not_supported_exception.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/delegate_repository.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/update_delegate_send_as_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/update_delegate_send_as_interactor.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'update_delegate_send_as_interactor_test.mocks.dart';

@GenerateNiceMocks([MockSpec<DelegateRepository>()])
void main() {
  final session = DelegationFixtures.withSendAs(DelegationFixtures.session());
  final personalAccountId = DelegationFixtures.aliceAccountId;
  final otherAccountId = DelegationFixtures.bobAccountId;
  final delegate = Delegate(id: Id('delegate-1'), username: 'bob@example.com');
  final updated = Delegate(id: Id('delegate-1'), username: 'bob@example.com', sendAs: false);
  late MockDelegateRepository repository;
  late UpdateDelegateSendAsInteractor interactor;

  setUp(() {
    repository = MockDelegateRepository();
    interactor = UpdateDelegateSendAsInteractor(repository);
  });

  test('should update the delegate on my personal account and emit the refreshed list', () async {
    when(repository.updateDelegateSendAs(personalAccountId, delegate, false)).thenAnswer((_) async => [updated]);

    await expectLater(
      interactor.execute(session, delegate, false),
      emitsInOrder([
        Right(UpdatingDelegateSendAs()),
        Right(UpdateDelegateSendAsSuccess([updated])),
        emitsDone,
      ]),
    );
    verify(repository.updateDelegateSendAs(personalAccountId, delegate, false)).called(1);
    verifyNever(repository.updateDelegateSendAs(otherAccountId, any, any));
  });

  test('should emit success with a null list when the re-read failed', () async {
    when(repository.updateDelegateSendAs(personalAccountId, delegate, true)).thenAnswer((_) async => null);

    await expectLater(
      interactor.execute(session, delegate, true),
      emitsInOrder([
        Right(UpdatingDelegateSendAs()),
        Right(UpdateDelegateSendAsSuccess(null)),
      ]),
    );
  });

  test('should emit a failure when the repository throws', () async {
    final exception = Exception('forbidden');
    when(repository.updateDelegateSendAs(personalAccountId, delegate, false)).thenThrow(exception);

    await expectLater(
      interactor.execute(session, delegate, false),
      emitsInOrder([
        Right(UpdatingDelegateSendAs()),
        Left(UpdateDelegateSendAsFailure(exception)),
        emitsDone,
      ]),
    );
  });

  test('should emit a failure without calling the server WHEN the session does not advertise sendAsSupported', () async {
    await expectLater(
      interactor.execute(DelegationFixtures.session(), delegate, false),
      emitsInOrder([
        Left(UpdateDelegateSendAsFailure(const DelegateSendAsNotSupportedException())),
        emitsDone,
      ]),
    );
    verifyZeroInteractions(repository);
  });
}
