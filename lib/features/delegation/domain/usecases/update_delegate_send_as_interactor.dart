import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:delegation/model/delegate.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/exceptions/delegate_send_as_not_supported_exception.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/repository/delegate_repository.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/update_delegate_send_as_state.dart';

class UpdateDelegateSendAsInteractor {
  final DelegateRepository _repository;

  UpdateDelegateSendAsInteractor(this._repository);

  /// Always acts on my personal account: the server refuses a delegated one.
  Stream<Either<Failure, Success>> execute(Session session, Delegate delegate, bool sendAs) async* {
    if (!session.supportsDelegateSendAs) {
      yield Left(UpdateDelegateSendAsFailure(const DelegateSendAsNotSupportedException()));
      return;
    }
    try {
      yield Right(UpdatingDelegateSendAs());
      final delegates = await _repository.updateDelegateSendAs(session.accountId, delegate, sendAs);
      yield Right(UpdateDelegateSendAsSuccess(delegates));
    } catch (e) {
      yield Left(UpdateDelegateSendAsFailure(e));
    }
  }
}
