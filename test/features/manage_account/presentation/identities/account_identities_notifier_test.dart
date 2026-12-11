import 'dart:async';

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
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/riverpod_account_identities_source.dart';

import '../../../../fixtures/delegation_fixtures.dart';

/// Answers each `Identity/get` when the test completes it.
class _ControlledInteractor extends Fake implements GetAllIdentitiesInteractor {
  final List<({AccountId accountId, Completer<Either<Failure, Success>> answer})> requests = [];

  int callsFor(AccountId accountId) => requests.where((r) => r.accountId == accountId).length;

  void answer(int index, List<Identity> identities) =>
      requests[index].answer.complete(Right(GetAllIdentitiesSuccess(identities, null)));

  @override
  Stream<Either<Failure, Success>> execute(Session session, AccountId accountId, {Properties? properties}) async* {
    final answer = Completer<Either<Failure, Success>>();
    requests.add((accountId: accountId, answer: answer));
    yield Right(GetAllIdentitiesLoading());
    yield await answer.future;
  }
}

void main() {
  final session = DelegationFixtures.session();
  final alice = DelegationFixtures.aliceAccountId;
  final bob = DelegationFixtures.bobAccountId;
  final first = Identity(id: IdentityId(Id('first')), email: 'first@domain.tld');
  final second = Identity(id: IdentityId(Id('second')), email: 'second@domain.tld');

  late _ControlledInteractor interactor;
  late ProviderContainer container;
  late RiverpodAccountIdentitiesSource source;

  setUp(() {
    interactor = _ControlledInteractor();
    Get.put<GetAllIdentitiesInteractor>(interactor);
    container = ProviderContainer();
    source = RiverpodAccountIdentitiesSource(container);
  });

  tearDown(() {
    container.dispose();
    Get.reset();
  });

  Future<Either<Failure, Success>> answeredLoad(int index, List<Identity> identities) async {
    final load = source.load(session, alice).last;
    await pumpEventQueue();
    interactor.answer(index, identities);
    return load;
  }

  group('load', () {
    test('SHOULD NOT request the identities again WHEN they are cached', () async {
      await answeredLoad(0, [first]);

      final cached = await source.load(session, alice).toList();

      expect(interactor.callsFor(alice), 1);
      expect(cached, hasLength(1), reason: 'a cached answer shows no loading state');
      expect((cached.single.toIterable().single as GetAllIdentitiesSuccess).identities, [first]);
    });

    test('requests the identities once for readers that load at the same time', () async {
      final loads = Future.wait([source.load(session, alice).last, source.load(session, alice).last]);
      await pumpEventQueue();
      interactor.answer(0, [first]);
      final results = await loads;

      expect(interactor.callsFor(alice), 1);
      for (final result in results) {
        expect((result.toIterable().single as GetAllIdentitiesSuccess).identities, [first]);
      }
    });

    test('gives a reader that loads during a refresh the answer of that refresh', () async {
      await answeredLoad(0, [first]);
      final refreshing = source.refresh(session, alice).last;
      await pumpEventQueue();
      final loading = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(1, [second]);

      final loaded = await loading;
      await refreshing;

      expect(interactor.callsFor(alice), 2);
      expect((loaded.toIterable().single as GetAllIdentitiesSuccess).identities, [second]);
    });

    test('keeps the identities of each account apart', () async {
      await answeredLoad(0, [first]);
      final bobLoad = source.load(session, bob).last;
      await pumpEventQueue();
      interactor.answer(1, [second]);
      await bobLoad;

      expect(source.cachedOf(alice), [first]);
      expect(source.cachedOf(bob), [second]);
    });

    test('shares an unmodifiable list, so no reader changes what another reads', () async {
      await answeredLoad(0, [first]);

      expect(() => source.cachedOf(alice)!.add(second), throwsUnsupportedError);
    });
  });

  group('refresh', () {
    test('SHOULD NOT let an older answer replace a newer one', () async {
      final older = source.refresh(session, alice).last;
      await pumpEventQueue();
      final newer = source.refresh(session, alice).last;
      await pumpEventQueue();

      interactor.answer(1, [second]);
      await newer;
      interactor.answer(0, [first]);
      final olderResult = await older;

      expect(source.cachedOf(alice), [second]);
      expect((olderResult.toIterable().single as GetAllIdentitiesSuccess).identities, [second]);
    });

    test('keeps the cached identities WHEN a refresh fails, and loads again on the next read', () async {
      await answeredLoad(0, [first]);
      final failing = source.refresh(session, alice).last;
      await pumpEventQueue();
      interactor.requests[1].answer.complete(Left(GetAllIdentitiesFailure(Exception('offline'))));

      expect((await failing).isLeft(), isTrue);
      expect(source.cachedOf(alice), [first]);

      final retry = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(2, [second]);

      expect(((await retry).toIterable().single as GetAllIdentitiesSuccess).identities, [second]);
      expect(source.cachedOf(alice), [second]);
    });

    test('gives the cached identities WHEN the read after a failed refresh fails too', () async {
      await answeredLoad(0, [first]);
      final failing = source.refresh(session, alice).last;
      await pumpEventQueue();
      interactor.requests[1].answer.complete(Left(GetAllIdentitiesFailure(Exception('offline'))));
      await failing;

      final retry = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.requests[2].answer.complete(Left(GetAllIdentitiesFailure(Exception('offline'))));

      expect(((await retry).toIterable().single as GetAllIdentitiesSuccess).identities, [first]);
    });

    test('gives a reader that loads during a failing refresh the cached identities', () async {
      await answeredLoad(0, [first]);
      final refreshing = source.refresh(session, alice).last;
      await pumpEventQueue();
      final loading = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.requests[1].answer.complete(Left(GetAllIdentitiesFailure(Exception('offline'))));

      expect((await refreshing).isLeft(), isTrue, reason: 'the refresh itself still reports its failure');
      expect(((await loading).toIterable().single as GetAllIdentitiesSuccess).identities, [first]);
    });

    test('loads again on the next read WHEN the first load fails', () async {
      final failing = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.requests[0].answer.complete(Left(GetAllIdentitiesFailure(Exception('offline'))));
      await failing;

      final retry = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(1, [first]);
      await retry;

      expect(interactor.callsFor(alice), 2);
      expect(source.cachedOf(alice), [first]);
    });
  });

  group('progress', () {
    test('reports loading on the first load, not WHEN the identities are cached', () async {
      final firstStates = source.load(session, alice).toList();
      await pumpEventQueue();
      interactor.answer(0, [first]);
      expect((await firstStates).map((state) => state.fold((f) => f, (s) => s)).first, isA<GetAllIdentitiesLoading>());

      final cachedStates = await source.load(session, alice).toList();

      expect(cachedStates, hasLength(1));
      expect(cachedStates.single.fold((f) => f, (s) => s), isA<GetAllIdentitiesSuccess>());
    });

    test('reports loading on every refresh, also WHEN the identities are cached', () async {
      await answeredLoad(0, [first]);

      final refreshStates = source.refresh(session, alice).toList();
      await pumpEventQueue();
      interactor.answer(1, [first, second]);
      final states = (await refreshStates).map((state) => state.fold((f) => f, (s) => s)).toList();

      expect(states.first, isA<GetAllIdentitiesLoading>());
      expect(states.last, isA<GetAllIdentitiesSuccess>());
    });

    test('answers a failure WHEN the request throws, and loads again on the next read', () async {
      final failing = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.requests[0].answer.completeError(Exception('socket closed'));

      final result = await failing;
      expect(result.fold((f) => f, (s) => s), isA<GetAllIdentitiesFailure>());

      final retry = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(1, [first]);
      await retry;
      expect(source.cachedOf(alice), [first]);
    });
  });

  group('clear', () {
    test('SHOULD NOT let an answer that arrives after it fill the cache again', () async {
      final load = source.load(session, alice).last;
      await pumpEventQueue();

      source.clear();
      expect(source.cachedOf(alice), isNull);
      interactor.answer(0, [first]);
      await load;

      expect(source.cachedOf(alice), isNull);
    });

    test('SHOULD NOT let a read after it join a load started before it', () async {
      final staleLoad = source.load(session, alice).last;
      await pumpEventQueue();

      source.clear();
      final freshLoad = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(0, [first]);
      interactor.answer(1, [second]);
      await staleLoad;
      await freshLoad;

      expect(interactor.callsFor(alice), 2);
      expect(source.cachedOf(alice), [second]);
    });

    test('forgets the cached identities, so the next read requests them', () async {
      await answeredLoad(0, [first]);

      source.clear();

      expect(source.cachedOf(alice), isNull);
      final reload = source.load(session, alice).last;
      await pumpEventQueue();
      interactor.answer(1, [second]);
      await reload;
      expect(interactor.callsFor(alice), 2);
    });
  });
}
