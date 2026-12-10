import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/riverpod_account_identities_source.dart';

/// Registers an empty shared identities cache that loads through the `GetAllIdentitiesInteractor` GetX holds.
AccountIdentitiesSource putAccountIdentitiesSource() =>
    _replaceAccountIdentitiesSource(RiverpodAccountIdentitiesSource(ProviderContainer()));

/// Registers a cache that never answers, for tests where identities play no part.
AccountIdentitiesSource putSilentAccountIdentitiesSource() =>
    _replaceAccountIdentitiesSource(_SilentAccountIdentitiesSource());

AccountIdentitiesSource _replaceAccountIdentitiesSource(AccountIdentitiesSource source) {
  // Replaced rather than deleted on teardown: controllers still read it from their onClose.
  Get.delete<AccountIdentitiesSource>(force: true);
  return Get.put<AccountIdentitiesSource>(source);
}

class _SilentAccountIdentitiesSource implements AccountIdentitiesSource {
  @override
  List<Identity>? cachedOf(AccountId accountId) => null;

  @override
  Stream<Either<Failure, Success>> load(Session session, AccountId accountId) => const Stream.empty();

  @override
  Stream<Either<Failure, Success>> refresh(Session session, AccountId accountId) => const Stream.empty();

  @override
  void clear() {}
}
