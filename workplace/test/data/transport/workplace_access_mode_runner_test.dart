import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_uploaded_file.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';
import 'package:workplace/domain/entity/workplace_upload_transfer.dart';
import 'package:workplace/domain/entity/workplace_upload_file_spec.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/state/workplace_intent_state.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/usecase/workplace_call.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

import '../../test_utils/capturing_logger.dart';

// Queued items in order: a String succeeds, anything else is thrown.
class _FakeWorkplaceRepository implements WorkplaceRepository {
  final List<dynamic> _tokenQueue;

  /// Fired with each call's index before its response is served.
  final void Function(int index)? onCall;
  int exchangeCallCount = 0;
  final List<String> exchangedIdTokens = [];

  _FakeWorkplaceRepository(this._tokenQueue, {this.onCall});

  @override
  Future<bool> hasFlatSubdomains(WorkplaceRequestContext context) async => false;

  @override
  Future<String> exchangeToken(Uri platformUrl, String oidcIdToken) async {
    final index = exchangeCallCount++;
    exchangedIdTokens.add(oidcIdToken);
    onCall?.call(index);
    var item = _tokenQueue.removeAt(0);
    if (item is Future) item = await item;
    if (item is String) return item;
    throw item as Object;
  }

  @override
  Future<WorkplaceIntent> createIntent({
    required Uri platformUrl,
    required WorkplaceAccessMode accessMode,
    required WorkplaceIntentConfig config,
  }) => throw UnimplementedError();

  @override
  Future<DriveUploadedFile> uploadFile({
    required WorkplaceRequestContext context,
    required WorkplaceUploadFileSpec spec,
    WorkplaceUploadTransfer transfer = const WorkplaceUploadTransfer(),
  }) => throw UnimplementedError();

  @override
  Future<Uri> createShareLink({
    required WorkplaceRequestContext context,
    required String fileId,
  }) => throw UnimplementedError();
}

// Ends after the loading state without ever yielding a token.
class _TokenlessExchangeInteractor extends ExchangeDriveTokenInteractor {
  _TokenlessExchangeInteractor() : super(_FakeWorkplaceRepository([]));

  @override
  Stream<Either<Failure, Success>> execute(Uri platformUrl, String oidcIdToken) async* {
    yield Right(ExchangingWorkplaceToken());
  }
}

class _RecordingCall extends WorkplaceCall<String> {
  final BridgePolicy _bridgePolicy;
  final Future<String> Function(WorkplaceAccessMode accessMode) _onCall;
  final List<WorkplaceAccessMode> calls = [];

  _RecordingCall({
    this._bridgePolicy = BridgePolicy.noBearerReplay,
    required this._onCall,
  });

  @override
  BridgePolicy get bridgePolicy => _bridgePolicy;

  @override
  Future<String> call(WorkplaceAccessMode accessMode) {
    calls.add(accessMode);
    return _onCall(accessMode);
  }
}

void main() {
  final platformUrl = Uri.parse('https://platform.example.com');

  DioException statusError(int code) => DioException(
        requestOptions: RequestOptions(path: ''),
        response: Response(statusCode: code, requestOptions: RequestOptions(path: '')),
        type: DioExceptionType.badResponse,
      );

  WorkplaceAccessModeRunner makeRunner({
    required _FakeWorkplaceRepository repository,
    String? Function()? oidcTokenGetter,
    OidcRefreshTrigger? oidcRefreshTrigger,
    bool Function()? isBridgeAvailable,
  }) =>
      WorkplaceAccessModeRunner(
        exchangeTokenInteractor: ExchangeDriveTokenInteractor(repository),
        oidcTokenGetter: oidcTokenGetter ?? () => 'oidc-token',
        oidcRefreshTrigger: oidcRefreshTrigger ?? () async => null,
        isBridgeAvailable: isBridgeAvailable ?? () => false,
      );

  _RecordingCall bearerEchoCall({
    BridgePolicy bridgePolicy = BridgePolicy.noBearerReplay,
  }) => _RecordingCall(
        bridgePolicy: bridgePolicy,
        onCall: (mode) async => (mode as BearerTokenAccessMode).accessToken,
      );

  _RecordingCall scriptedCall(BridgePolicy policy, {bool bridgeFails = false}) => _RecordingCall(
        bridgePolicy: policy,
        onCall: (mode) async {
          if (mode is! BridgeAccessMode) return 'bearer-result';
          if (bridgeFails) throw StateError('bridge rejected');
          return 'bridge-result';
        },
      );

  ({OidcRefreshTrigger trigger, int Function() callCount}) countingTrigger(
    String returns,
  ) {
    var count = 0;
    return (
      trigger: () async {
        count++;
        return returns;
      },
      callCount: () => count,
    );
  }

  group('WorkplaceAccessModeRunner::run::', () {
    test('throws WorkplaceTokenUnavailableException when oidcTokenGetter returns null', () async {
      final runner = makeRunner(
        repository: _FakeWorkplaceRepository([]),
        oidcTokenGetter: () => null,
      );

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        throwsA(isA<WorkplaceTokenUnavailableException>().having(
          (e) => e.reason, 'reason', contains('OIDC token'),
        )),
      );
    });

    test('throws WorkplaceTokenUnavailableException without calling the action when the exchange yields no token', () async {
      final runner = WorkplaceAccessModeRunner(
        exchangeTokenInteractor: _TokenlessExchangeInteractor(),
        oidcTokenGetter: () => 'oidc-token',
        oidcRefreshTrigger: () async => null,
        isBridgeAvailable: () => false,
      );
      final action = bearerEchoCall();

      await expectLater(
        runner.run(platformUrl, action),
        throwsA(isA<WorkplaceTokenUnavailableException>().having(
          (e) => e.reason, 'reason', contains('exchange failed'),
        )),
      );
      expect(action.calls, isEmpty);
    });

    test('resolves BearerTokenAccessMode and calls the action when exchange succeeds', () async {
      final repository = _FakeWorkplaceRepository(['drive-token']);
      final runner = makeRunner(repository: repository);

      final result = await runner.run(platformUrl, bearerEchoCall());

      expect(result, equals('drive-token'));
    });

    for (final code in [400, 401]) {
      test('retries once via oidcRefreshTrigger after a $code, then succeeds', () async {
        final repository = _FakeWorkplaceRepository([statusError(code), 'drive-token']);
        final refresh = countingTrigger('refreshed-oidc-token');
        final runner = makeRunner(repository: repository, oidcRefreshTrigger: refresh.trigger);

        final result = await runner.run(platformUrl, bearerEchoCall());

        expect(refresh.callCount(), equals(1));
        expect(result, equals('drive-token'));
        expect(repository.exchangedIdTokens, equals(['oidc-token', 'refreshed-oidc-token']));
      });
    }

    test('does not retry twice when the refreshed token also gets a 401', () async {
      final repository = _FakeWorkplaceRepository([statusError(401), statusError(401)]);
      final refresh = countingTrigger('refreshed-oidc-token');
      final runner = makeRunner(repository: repository, oidcRefreshTrigger: refresh.trigger);

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        throwsA(isA<DioException>()),
      );
      expect(refresh.callCount(), equals(1));
    });

    test('does not retry when the refresh keeps the id token that just 401ed', () async {
      final repository = _FakeWorkplaceRepository([statusError(401)]);
      final refresh = countingTrigger('oidc-token');
      final runner = makeRunner(
        repository: repository,
        oidcTokenGetter: () => 'oidc-token',
        oidcRefreshTrigger: refresh.trigger,
      );

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        throwsA(isA<DioException>()),
      );
      expect(refresh.callCount(), equals(1));
      expect(repository.exchangeCallCount, equals(1));
    });

    test('propagates the oidcRefreshTrigger failure after a 401 with no second exchange', () async {
      final repository = _FakeWorkplaceRepository([statusError(401)]);
      final rejection = StateError('refresh rejected by the server');
      final runner = makeRunner(
        repository: repository,
        oidcRefreshTrigger: () async => throw rejection,
      );

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        throwsA(same(rejection)),
      );
      expect(repository.exchangeCallCount, equals(1));
    });

    test('reuses the already-refreshed token when a second 401 arrives late, with one refresh', () async {
      const staleToken = 'old-oidc-token';
      const refreshedToken = 'refreshed-oidc-token';
      var isStale = true;
      var refreshCount = 0;
      Future<String?> refresh() async {
        refreshCount++;
        isStale = false;
        return refreshedToken;
      }

      final repository = _FakeWorkplaceRepository(
        [
          statusError(401), // A: stale token
          'drive-token', // A: retry with refreshed token
          statusError(401), // B: was already in flight with the stale token
          'drive-token', // B: retry reuses A's refreshed token, no new refresh
        ],
        // Simulates A's refresh landing before B's stale response arrives.
        onCall: (index) {
          if (index == 2) isStale = false;
        },
      );
      final runner = makeRunner(
        repository: repository,
        oidcTokenGetter: () => isStale ? staleToken : refreshedToken,
        oidcRefreshTrigger: refresh,
      );

      final resultA = await runner.run(platformUrl, bearerEchoCall());
      runner.clearDriveToken(); // So B exchanges instead of reusing A's token.
      isStale = true; // B started before A's refresh landed.
      final resultB = await runner.run(platformUrl, bearerEchoCall());

      expect(refreshCount, equals(1));
      expect(resultA, equals('drive-token'));
      expect(resultB, equals('drive-token'));
      expect(
        repository.exchangedIdTokens,
        equals([staleToken, refreshedToken, staleToken, refreshedToken]),
      );
    });

    test('never triggers a refresh when the exchange fails without a 4xx response', () async {
      final repository = _FakeWorkplaceRepository([
        DioException(requestOptions: RequestOptions(path: ''), type: DioExceptionType.connectionError),
      ]);
      final refresh = countingTrigger('refreshed-oidc-token');
      final runner = makeRunner(repository: repository, oidcRefreshTrigger: refresh.trigger);

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        throwsA(isA<DioException>()),
      );
      // A network error is not a stale token; refreshing would be pointless.
      expect(refresh.callCount(), equals(0));
      expect(repository.exchangeCallCount, equals(1));
    });

    test('throws the original 401 when the refresh trigger yields no token', () async {
      final repository = _FakeWorkplaceRepository([statusError(401)]);
      final runner = makeRunner(repository: repository, oidcRefreshTrigger: () async => null);

      await expectLater(
        runner.run(platformUrl, bearerEchoCall()),
        // Not a StateError from a null access token: the 401 is the real cause.
        throwsA(isA<DioException>().having(
          (e) => e.response?.statusCode, 'statusCode', 401,
        )),
      );
      expect(repository.exchangeCallCount, equals(1));
    });

    test('BridgePolicy.never never invokes the bridge and runs the exchange once', () async {
      final repository = _FakeWorkplaceRepository(['drive-token']);
      final runner = makeRunner(repository: repository);
      final action = bearerEchoCall(bridgePolicy: BridgePolicy.never);

      final result = await runner.run(platformUrl, action);

      expect(result, equals('drive-token'));
      expect(repository.exchangeCallCount, equals(1));
      expect(action.calls.single, isA<BearerTokenAccessMode>());
    });
  });

  group('WorkplaceAccessModeRunner::run::bridge::', () {
    test('BridgePolicy.never skips an available bridge and runs over bearer token', () async {
      final runner = makeRunner(
        repository: _FakeWorkplaceRepository(['drive-token']),
        isBridgeAvailable: () => true,
      );
      final call = scriptedCall(BridgePolicy.never);

      final result = await runner.run(platformUrl, call);

      expect(result, equals('bearer-result'));
      expect(call.calls, [isA<BearerTokenAccessMode>()]);
    });

    for (final policy in [BridgePolicy.noBearerReplay, BridgePolicy.bearerReplay]) {
      test('returns the bridge result without an exchange (bridgePolicy: $policy)', () async {
        final repository = _FakeWorkplaceRepository([]);
        final runner = makeRunner(repository: repository, isBridgeAvailable: () => true);
        final call = scriptedCall(policy);

        final result = await runner.run(platformUrl, call);

        expect(result, equals('bridge-result'));
        expect(call.calls, [isA<BridgeAccessMode>()]);
        expect(repository.exchangeCallCount, equals(0));
      });
    }

    test('noBearerReplay propagates a bridge failure and never exchanges', () async {
      final repository = _FakeWorkplaceRepository([]);
      final runner = makeRunner(repository: repository, isBridgeAvailable: () => true);

      await expectLater(
        runner.run(platformUrl, scriptedCall(BridgePolicy.noBearerReplay, bridgeFails: true)),
        throwsA(isA<StateError>().having((e) => e.message, 'message', 'bridge rejected')),
      );
      expect(repository.exchangeCallCount, equals(0));
    });

    test('bearerReplay retries over bearer token when the bridge call throws', () async {
      final runner = makeRunner(
        repository: _FakeWorkplaceRepository(['drive-token']),
        isBridgeAvailable: () => true,
      );
      final call = scriptedCall(BridgePolicy.bearerReplay, bridgeFails: true);

      final result = await runner.run(platformUrl, call);

      expect(result, equals('bearer-result'));
      expect(call.calls, [isA<BridgeAccessMode>(), isA<BearerTokenAccessMode>()]);
    });

    test('bearerReplay surfaces the bearer error when the exchange also fails', () async {
      final runner = makeRunner(
        repository: _FakeWorkplaceRepository([statusError(500)]),
        isBridgeAvailable: () => true,
      );
      final call = scriptedCall(BridgePolicy.bearerReplay, bridgeFails: true);

      await expectLater(
        runner.run(platformUrl, call),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 500)),
      );
      expect(call.calls, [isA<BridgeAccessMode>()]);
    });
  });

  Future<BearerTokenAccessMode> modeOf(
    WorkplaceAccessModeRunner runner, [
    Uri? url,
  ]) async =>
      await runner.run(
        url ?? platformUrl,
        WorkplaceClosureCall<WorkplaceAccessMode>(BridgePolicy.never, (mode) async => mode),
      ) as BearerTokenAccessMode;

  Future<String> tokenOf(WorkplaceAccessModeRunner runner, [Uri? url]) async =>
      (await modeOf(runner, url)).accessToken;

  final otherServer = Uri.parse('https://other.example.com');
  final ended = throwsA(isA<WorkplaceTokenUnavailableException>().having(
    (e) => e.reason,
    'reason',
    contains('session ended'),
  ));

  group('WorkplaceAccessModeRunner::reuse::', () {
    test('two calls cost one exchange', () async {
      final repository = _FakeWorkplaceRepository(['token-1']);
      final runner = makeRunner(repository: repository);

      expect([await tokenOf(runner), await tokenOf(runner)], ['token-1', 'token-1']);
      expect(repository.exchangeCallCount, 1);
    });

    test('calls that start during an exchange share it', () async {
      final pending = Completer<String>();
      final repository = _FakeWorkplaceRepository([pending.future]);
      final runner = makeRunner(repository: repository);

      final calls = Future.wait([tokenOf(runner), tokenOf(runner)]);
      pending.complete('token-1');

      expect(await calls, ['token-1', 'token-1']);
      expect(repository.exchangeCallCount, 1);
    });

    test('calls that share a failed exchange fail together and store nothing', () async {
      // Failed before the fake repository listens.
      final pending = Completer<String>()..future.ignore();
      final repository = _FakeWorkplaceRepository([pending.future, 'token-2']);
      final runner = makeRunner(repository: repository);

      final first = expectLater(tokenOf(runner), throwsA(isA<DioException>()));
      final second = expectLater(tokenOf(runner), throwsA(isA<DioException>()));
      pending.completeError(statusError(500));
      await Future.wait([first, second]);

      expect(await tokenOf(runner), 'token-2');
      expect(repository.exchangeCallCount, 2);
    });

    test('the same origin with another path reuses the token', () async {
      final repository = _FakeWorkplaceRepository(['token-1']);
      final runner = makeRunner(repository: repository);

      await tokenOf(runner);

      expect(await tokenOf(runner, platformUrl.replace(path: '/drive')), 'token-1');
    });

    test('another server exchanges every time and leaves the stored token', () async {
      final repository = _FakeWorkplaceRepository(['token-1', 'other-1', 'other-2']);
      final runner = makeRunner(repository: repository);

      await tokenOf(runner);

      expect(await tokenOf(runner, otherServer), 'other-1');
      expect(await tokenOf(runner, otherServer), 'other-2');
      expect(await tokenOf(runner), 'token-1');
    });

    test('a call with no OIDC token does not choose the stored server', () async {
      String? oidcToken;
      final repository = _FakeWorkplaceRepository(['token-1']);
      final runner = makeRunner(repository: repository, oidcTokenGetter: () => oidcToken);

      await expectLater(
        tokenOf(runner, otherServer),
        throwsA(isA<WorkplaceTokenUnavailableException>()),
      );
      oidcToken = 'oidc-token';

      expect([await tokenOf(runner), await tokenOf(runner)], ['token-1', 'token-1']);
    });
  });

  group('WorkplaceAccessModeRunner::renew::', () {
    test('a refused stored token is exchanged once and later calls reuse it', () async {
      final repository = _FakeWorkplaceRepository(['token-1', 'token-2']);
      final runner = makeRunner(repository: repository);
      final mode = await modeOf(runner);

      await mode.lease.renew('token-1');

      expect(mode.accessToken, 'token-2');
      expect(await tokenOf(runner), 'token-2');
      expect(repository.exchangeCallCount, 2);
    });

    test('logs the new exchange, never the token', () async {
      final runner = makeRunner(repository: _FakeWorkplaceRepository(['token-1', 'token-2']));
      final mode = await modeOf(runner);
      final logger = CapturingLogger.register();

      await mode.lease.renew('token-1');

      expect(logger.messages, contains('running a new exchange'));
      expect(logger.messages, isNot(anyOf(contains('token-1'), contains('token-2'))));
    });

    test('a refusal of an older token takes the newer one', () async {
      final repository = _FakeWorkplaceRepository(['token-1', 'token-2']);
      final runner = makeRunner(repository: repository);
      final first = await modeOf(runner);
      final late = await modeOf(runner);

      await first.lease.renew('token-1');
      await late.lease.renew('token-1');

      expect(late.accessToken, 'token-2');
      expect(repository.exchangeCallCount, 2);
    });

    test('concurrent refusals share one exchange', () async {
      final pending = Completer<String>();
      final repository = _FakeWorkplaceRepository(['token-1', pending.future]);
      final runner = makeRunner(repository: repository);
      final first = await modeOf(runner);
      final second = await modeOf(runner);

      final renewals = Future.wait([
        first.lease.renew('token-1'),
        second.lease.renew('token-1'),
      ]);
      pending.complete('token-2');
      await renewals;

      expect([first.accessToken, second.accessToken], ['token-2', 'token-2']);
      expect(repository.exchangeCallCount, 2);
    });

    test('a lease for another server renews by its own exchange', () async {
      final repository = _FakeWorkplaceRepository(['token-1', 'other-1', 'other-2']);
      final runner = makeRunner(repository: repository);
      await tokenOf(runner);
      final other = await modeOf(runner, otherServer);

      await other.lease.renew('other-1');

      expect(other.accessToken, 'other-2');
      expect(await tokenOf(runner), 'token-1');
    });

    test('a failed renewal is a token failure, not the refused request', () async {
      final repository = _FakeWorkplaceRepository(['token-1', statusError(403)]);
      final runner = makeRunner(repository: repository);
      final mode = await modeOf(runner);

      await expectLater(
        mode.lease.renew('token-1'),
        throwsA(isA<WorkplaceTokenUnavailableException>()),
      );
    });

    test('a renewal with no answer names the connection failure', () async {
      final repository = _FakeWorkplaceRepository([
        'token-1',
        DioException(
          requestOptions: RequestOptions(path: ''),
          type: DioExceptionType.connectionTimeout,
        ),
      ]);
      final mode = await modeOf(makeRunner(repository: repository));

      await expectLater(
        mode.lease.renew('token-1'),
        throwsA(isA<WorkplaceTokenUnavailableException>().having(
          (e) => e.reason, 'reason', contains('connectionTimeout'),
        )),
      );
    });

    test('a blank exchanged token is not stored', () async {
      final repository = _FakeWorkplaceRepository([' ', 'token-2']);
      final runner = makeRunner(repository: repository);

      await expectLater(tokenOf(runner), throwsA(isA<WorkplaceTokenUnavailableException>()));

      expect(await tokenOf(runner), 'token-2');
    });
  });

  group('WorkplaceAccessModeRunner::clearDriveToken::', () {
    test('the next call exchanges again and may choose another server', () async {
      final repository = _FakeWorkplaceRepository(['token-1', 'other-1']);
      final runner = makeRunner(repository: repository);
      await tokenOf(runner);

      runner.clearDriveToken();

      expect(await tokenOf(runner, otherServer), 'other-1');
      expect(await tokenOf(runner, otherServer), 'other-1');
    });

    test('a lease from an ended session neither sends nor renews', () async {
      final repository = _FakeWorkplaceRepository(['token-1']);
      final runner = makeRunner(repository: repository);
      final mode = await modeOf(runner);

      runner.clearDriveToken();

      expect(mode.lease.ensureCurrent, ended);
      await expectLater(mode.lease.renew('token-1'), ended);
      expect(repository.exchangeCallCount, 1);
    });

    test('an exchange in flight fails and does not disturb the next one', () async {
      final old = Completer<String>();
      final next = Completer<String>();
      final repository = _FakeWorkplaceRepository([old.future, next.future]);
      final runner = makeRunner(repository: repository);

      final oldCall = expectLater(tokenOf(runner), ended);
      runner.clearDriveToken();
      final nextCall = tokenOf(runner);
      old.complete('old-token');
      await oldCall;
      final joined = tokenOf(runner);
      next.complete('next-token');

      expect(await Future.wait([nextCall, joined]), ['next-token', 'next-token']);
      expect(repository.exchangeCallCount, 2);
    });

    test('an exchange refused after the session ended reads no OIDC token again', () async {
      // Failed before the fake repository listens.
      final pending = Completer<String>()..future.ignore();
      var oidcReads = 0;
      final refresh = countingTrigger('refreshed-oidc-token');
      final runner = makeRunner(
        repository: _FakeWorkplaceRepository([pending.future]),
        oidcTokenGetter: () {
          oidcReads++;
          return 'oidc-token';
        },
        oidcRefreshTrigger: refresh.trigger,
      );

      final call = expectLater(tokenOf(runner), ended);
      runner.clearDriveToken();
      final readsAtClear = oidcReads;
      pending.completeError(statusError(401));
      await call;

      expect(oidcReads, readsAtClear);
      expect(refresh.callCount(), 0);
    });

    for (final refreshFails in [false, true]) {
      test('a session ending during the OIDC refresh stops the exchange (fails: $refreshFails)', () async {
        final refresh = Completer<String?>();
        final started = Completer<void>();
        final repository = _FakeWorkplaceRepository([statusError(401)]);
        final runner = makeRunner(
          repository: repository,
          oidcRefreshTrigger: () {
            started.complete();
            return refresh.future;
          },
        );

        final call = expectLater(tokenOf(runner), ended);
        await started.future;
        runner.clearDriveToken();
        refreshFails ? refresh.completeError(StateError('dead session')) : refresh.complete('new-oidc');
        await call;

        expect(repository.exchangeCallCount, 1);
      });
    }

    test('a bridge fallback from an ended session takes no token', () async {
      final bridge = Completer<String>();
      final repository = _FakeWorkplaceRepository([]);
      final runner = makeRunner(repository: repository, isBridgeAvailable: () => true);

      final call = expectLater(
        runner.run(
          platformUrl,
          WorkplaceClosureCall<String>(BridgePolicy.bearerReplay, (_) => bridge.future),
        ),
        ended,
      );
      runner.clearDriveToken();
      bridge.completeError(StateError('bridge rejected'));
      await call;

      expect(repository.exchangeCallCount, 0);
    });
  });
}
