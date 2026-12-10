import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/notifier/account_identities_notifier.dart';

/// Forwards to [accountIdentitiesProvider], the single source of truth, and keeps no state of its own.
class RiverpodAccountIdentitiesSource implements AccountIdentitiesSource {
  final ProviderContainer _container;

  RiverpodAccountIdentitiesSource(this._container);

  AccountIdentitiesNotifier _notifierOf(AccountId accountId) =>
      _container.read(accountIdentitiesProvider(accountId).notifier);

  @override
  List<Identity>? cachedOf(AccountId accountId) =>
      _container.read(accountIdentitiesProvider(accountId))?.identities;

  @override
  Stream<Either<Failure, Success>> load(Session session, AccountId accountId) async* {
    if (cachedOf(accountId) == null) yield Right(GetAllIdentitiesLoading());
    yield await _notifierOf(accountId).load(session);
  }

  @override
  Stream<Either<Failure, Success>> refresh(Session session, AccountId accountId) async* {
    yield Right(GetAllIdentitiesLoading());
    yield await _notifierOf(accountId).refresh(session);
  }

  @override
  void clear() => _container.invalidate(accountIdentitiesProvider);
}
