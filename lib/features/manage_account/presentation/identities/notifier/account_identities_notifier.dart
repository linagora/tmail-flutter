import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';

part 'account_identities_notifier.g.dart';

typedef IdentitiesLoadResult = Either<Failure, Success>;

/// The last `Identity/get` answer of one account, server defaults included, shared by every reader.
/// Each reader filters what it shows. See docs/decisions.md.
@Riverpod(keepAlive: true)
class AccountIdentitiesNotifier extends _$AccountIdentitiesNotifier {
  int _latestLoadId = 0;
  Future<IdentitiesLoadResult>? _pendingLoad;
  bool _lastLoadFailed = false;

  /// Found on each load: the binding is replaced when the user signs in again.
  GetAllIdentitiesInteractor get _getAllIdentitiesInteractor => Get.find<GetAllIdentitiesInteractor>();

  @override
  GetAllIdentitiesSuccess? build(AccountId accountId) {
    // Invalidation keeps this instance, so a load started before it must not answer later readers.
    _pendingLoad = null;
    _lastLoadFailed = false;
    _latestLoadId++;
    return null;
  }

  /// The load already running, else the cached answer, else a new load. A load after a failed one
  /// runs again, so a refresh that failed after a change never leaves the old list for good.
  Future<IdentitiesLoadResult> load(Session session) {
    final pending = _pendingLoad;
    if (pending != null) return pending.then(_cachedWhenFailed);
    final cached = state;
    if (cached == null) return refresh(session);
    if (_lastLoadFailed) return refresh(session).then(_cachedWhenFailed);
    return Future.value(Right(cached));
  }

  /// A new load whose answer replaces the cached one, also while an older load runs.
  Future<IdentitiesLoadResult> refresh(Session session) {
    final loadId = ++_latestLoadId;
    final interactor = _getAllIdentitiesInteractor;
    final pending = _fetch(interactor, session).then((result) => _settle(loadId, result));
    _pendingLoad = pending;
    return pending;
  }

  IdentitiesLoadResult _cachedWhenFailed(IdentitiesLoadResult result) {
    final cached = ref.mounted ? state : null;
    return result.isLeft() && cached != null ? Right(cached) : result;
  }

  Future<IdentitiesLoadResult> _fetch(GetAllIdentitiesInteractor interactor, Session session) async {
    try {
      return await interactor.execute(session, accountId).last;
    } catch (error) {
      return Left(GetAllIdentitiesFailure(error));
    }
  }

  FutureOr<IdentitiesLoadResult> _settle(int loadId, IdentitiesLoadResult result) {
    if (!ref.mounted) return result;
    if (loadId != _latestLoadId) {
      // A newer load answers every reader, so an older answer never replaces it.
      final cached = state;
      return _pendingLoad ?? (cached != null ? Right(cached) : result);
    }
    _pendingLoad = null;
    _lastLoadFailed = result.isLeft();
    return result.map((success) {
      if (success is! GetAllIdentitiesSuccess) return success;
      // Unmodifiable: a reader that edits its list must copy it first, so it never changes another's.
      final shared = GetAllIdentitiesSuccess(List.unmodifiable(success.identities ?? const []), success.state);
      state = shared;
      return shared;
    });
  }
}
