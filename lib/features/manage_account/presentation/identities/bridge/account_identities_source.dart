import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';

/// The only API GetX readers may use for identities, removed once they move to Riverpod (ADR-0092).
/// Lists are unmodifiable and hold every identity the server returned, server defaults included.
abstract interface class AccountIdentitiesSource {
  /// The identities last loaded for [accountId], or null before its first successful load.
  List<Identity>? cachedOf(AccountId accountId);

  /// Like `GetAllIdentitiesInteractor.execute`, but answers from the cache or from the load already running.
  Stream<Either<Failure, Success>> load(Session session, AccountId accountId);

  /// Like `GetAllIdentitiesInteractor.execute`: a new request whose answer replaces the cached one.
  Stream<Either<Failure, Success>> refresh(Session session, AccountId accountId);

  /// Drops every account's identities, for a new dashboard.
  void clear();
}

mixin AccountIdentitiesReader {
  AccountIdentitiesSource get accountIdentities => Get.find<AccountIdentitiesSource>();
}
