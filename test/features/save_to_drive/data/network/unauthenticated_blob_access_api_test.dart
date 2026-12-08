import 'dart:async';
import 'dart:io' show HandshakeException, HttpException, SocketException;

import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/http/converter/capabilities_converter.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/model/unauthenticated_blob_access.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';

part 'unauthenticated_blob_access_api_fakes.dart';

const _core = 'urn:ietf:params:jmap:core';
const _capability = 'com:linagora:params:jmap:unauthenticated:blob:access';
const _endpoint = 'https://jmap.example.com/{accountId}/{blobId}?token={token}';
const _token = '+/=';
const _expiry = '2026-08-28T12:05:00Z';
final _accountId = AccountId(Id('delegated'));
final _blobId = Id('blob');

void main() {
  late _FakeHttpClient client;
  late UnauthenticatedBlobAccessApi api;

  setUp(() {
    client = _FakeHttpClient();
    api = UnauthenticatedBlobAccessApi(client);
  });

  test('mints once per requested blob using the explicit account', () async {
    client.created = {
      'blob': {'token': _token, 'validUntil': _expiry},
      'no-expiry': {'token': _token},
    };
    final other = Id('no-expiry');
    final results = await api.mint(_session(), _accountId, [_blobId, other, _blobId]);
    final granted = results[_blobId] as BlobAccessGranted;

    expect(client.requests.single['using'], unorderedEquals([_core, _capability]));
    expect(_calls(client.requests.single).single.take(2), [
      'UnauthenticatedBlobAccess/set',
      {'accountId': 'delegated', 'create': {'blob': {}, 'no-expiry': {}}},
    ]);
    expect(granted.url.toString(), 'https://jmap.example.com/delegated/blob?token=%2B%2F%3D');
    expect(granted.url.queryParameters['token'], _token);
    expect(granted.validUntil, DateTime.parse(_expiry));
    expect((results[other] as BlobAccessGranted).validUntil, isNull);
  });

  test('mints a repeated blob only once when each call fits one blob', () async {
    await api.mint(_session(maxObjects: 1), _accountId, [_blobId, _blobId]);

    expect(client.requests.expand(_calls), hasLength(1));
  });

  test('batches 1201 ids into 500-object calls and 2-call requests', () async {
    final ids = List.generate(1201, (index) => Id('blob-$index'));
    final results = await api.mint(_session(maxObjects: 500, maxCalls: 2), _accountId, ids);
    final groups = client.requests.map((request) => _calls(request).map(
      (call) => ((call[1] as Map)['create'] as Map).length,
    ).toList());

    expect(groups, [[500, 500], [201]]);
    expect(results.keys, ids);
    expect(results.values, everyElement(isA<BlobAccessGranted>()));
  });

  test('reports per-blob errors and omitted results beside grants', () async {
    client.created = {'blob': {'token': _token}};
    client.notCreated = {
      'invalid': {'type': 'invalidArguments'},
      'missing': {'type': 'notFound'},
    };
    final ids = [_blobId, Id('invalid'), Id('missing'), Id('omitted')];
    final results = await api.mint(_session(), _accountId, ids);

    expect(results[_blobId], isA<BlobAccessGranted>());
    expect(ids.skip(1).map((id) => (results[id] as BlobAccessRefused).error.type),
        ['invalidArguments', 'notFound', 'serverFail']);
  });

  test('returns no results and sends no request for empty input', () async {
    expect(await api.mint(_session(), _accountId, []), isEmpty);
    expect(client.requests, isEmpty);
  });

  test('defaults to 50 objects per invocation and one invocation per request', () async {
    final ids = List.generate(51, (index) => Id('blob-$index'));
    await api.mint(_session(), _accountId, ids);

    expect(client.requests, hasLength(2));
    final firstCall = _calls(client.requests.first).single;
    final lastCall = _calls(client.requests.last).single;
    expect((firstCall[1] as Map)['create'], hasLength(50));
    expect((lastCall[1] as Map)['create'], {'blob-50': {}});
  });

  for (final endpoint in [
    null,
    '/{accountId}/{blobId}?token={token}',
    'ftp://jmap.example.com/{accountId}/{blobId}?token={token}',
    'https:///{accountId}/{blobId}?token={token}',
    'https://jmap.example.com/{accountId}/{blobId}',
    'https://jmap.example.com/{accountId}/{blobId?token={token}',
  ]) {
    test('rejects unavailable or invalid endpoint $endpoint before calling JMAP', () async {
      await expectLater(api.mint(_session(endpoint: endpoint), _accountId, [_blobId]),
          throwsA(isA<BlobAccessNotSupported>()));
      expect(client.requests, isEmpty);
    });
  }

  test('requires the capability on the requested account', () async {
    await expectLater(
      api.mint(_session(accountCapability: null), _accountId, [_blobId]),
      throwsA(isA<BlobAccessNotSupported>()),
    );
    expect(client.requests, isEmpty);
  });

  for (final type in ['unknownMethod', 'forbidden', 'serverUnavailable']) {
    test('maps JMAP method error $type', () async {
      client.methodError = type;
      final matcher = type == 'unknownMethod'
          ? isA<BlobAccessNotSupported>()
          : isA<BlobAccessDenied>().having((error) => error.type, 'type', type);
      await expectLater(api.mint(_session(), _accountId, [_blobId]), throwsA(matcher));
    });
  }

  test('maps a response without a token to serverFail', () async {
    client.created = {'blob': <String, dynamic>{}};

    await expectLater(
      api.mint(_session(), _accountId, [_blobId]),
      throwsA(isA<BlobAccessDenied>().having((error) => error.type, 'type', 'serverFail')),
    );
  });

  test('maps an unparsable validUntil to serverFail', () async {
    client.created = {'blob': {'token': _token, 'validUntil': 'not-a-date'}};

    await expectLater(
      api.mint(_session(), _accountId, [_blobId]),
      throwsA(isA<BlobAccessDenied>().having((error) => error.type, 'type', 'serverFail')),
    );
  });

  test('rejects a zero maxObjectsInSet before calling JMAP', () async {
    await expectLater(
      api.mint(_session(maxObjects: 0), _accountId, [_blobId]),
      throwsA(isA<BlobAccessDenied>().having((error) => error.type, 'type', 'serverFail')),
    );
    expect(client.requests, isEmpty);
  });

  test('rejects a zero maxCallsInRequest before calling JMAP', () async {
    await expectLater(
      api.mint(_session(maxCalls: 0), _accountId, [_blobId]),
      throwsA(isA<BlobAccessDenied>().having((error) => error.type, 'type', 'serverFail')),
    );
    expect(client.requests, isEmpty);
  });

  test('refuses every blob of a call missing from the response', () async {
    client.omitResponses = true;
    final ids = [_blobId, Id('other')];
    final results = await api.mint(_session(), _accountId, ids);

    expect(ids.map((id) => (results[id] as BlobAccessRefused).error.type),
        ['serverFail', 'serverFail']);
  });

  test('maps socket and Dio connectivity failures to BlobAccessTimeout', () async {
    for (final failure in [
      const SocketException('disconnected'),
      DioException(requestOptions: RequestOptions(path: ''), type: DioExceptionType.connectionTimeout),
      DioException(requestOptions: RequestOptions(path: ''), type: DioExceptionType.sendTimeout),
      DioException(requestOptions: RequestOptions(path: ''), type: DioExceptionType.receiveTimeout),
      DioException(requestOptions: RequestOptions(path: ''), type: DioExceptionType.connectionError),
    ]) {
      client.failure = failure;
      await expectLater(api.mint(_session(), _accountId, [_blobId]),
          throwsA(isA<BlobAccessTimeout>()));
    }
  });

  // On Android and iOS, Dio's IO adapter rethrows a SocketException (offline,
  // refused connection) and Dio wraps it with the unknown type.
  test('maps an offline device on mobile to BlobAccessTimeout', () async {
    client.failure = DioException(
      requestOptions: RequestOptions(path: ''),
      error: const SocketException('Failed host lookup'),
    );

    await expectLater(api.mint(_session(), _accountId, [_blobId]),
        throwsA(isA<BlobAccessTimeout>()));
  });

  for (final cause in [
    const HttpException('Connection closed before full header was received'),
    const HandshakeException('Connection terminated during handshake'),
  ]) {
    test('maps a mobile connection failure wrapping ${cause.runtimeType} to BlobAccessTimeout', () async {
      client.failure = DioException(
        requestOptions: RequestOptions(path: ''),
        error: cause,
      );

      await expectLater(api.mint(_session(), _accountId, [_blobId]),
          throwsA(isA<BlobAccessTimeout>()));
    });
  }

  test('keeps an HTTP failure as the original DioException', () async {
    final options = RequestOptions(path: '');
    final failure = DioException(
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 401),
      type: DioExceptionType.badResponse,
      error: const HttpException('Unauthorized'),
    );
    client.failure = failure;

    await expectLater(api.mint(_session(), _accountId, [_blobId]), throwsA(same(failure)));
  });

  test('times out at 15 seconds', () {
    fakeAsync((clock) {
      client.pending = Completer<Map<String, dynamic>>();
      Object? error;
      api.mint(_session(), _accountId, [_blobId]).then<void>((_) {
        fail('Expected the pending request to time out');
      }, onError: (Object failure) {
        error = failure;
      });
      clock.elapse(const Duration(milliseconds: 14999));
      expect(error, isNull);
      clock.elapse(const Duration(milliseconds: 1));
      expect(error, isA<BlobAccessTimeout>());
      expect(client.cancelToken?.isCancelled, isTrue);
    });
  });

  test('does not cancel a request that answers in time', () async {
    await api.mint(_session(), _accountId, [_blobId]);

    expect(client.cancelToken?.isCancelled, isFalse);
  });

  test('prefers the account endpoint over the session-wide one', () async {
    client.created = {'blob': {'token': _token}};
    final results = await api.mint(
      _session(accountCapability: {'endpoint': 'https://account.example.com/{accountId}/{blobId}?token={token}'}),
      _accountId,
      [_blobId],
    );

    expect((results[_blobId] as BlobAccessGranted).url.host, 'account.example.com');
  });

  test('keeps download URLs and tokens out of logs and toString', () async {
    final logger = _RecordingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logger);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);

    final results = await api.mint(_session(), _accountId, [_blobId]);
    final access = UnauthenticatedBlobAccess.fromJson({'token': _token});

    expect(logger.messages, isNotEmpty);
    for (final message in [...logger.messages, results.toString(), access.toString()]) {
      expect(message, isNot(contains('token=')));
      expect(message, isNot(contains(_token)));
    }
  });

  test('shows the refusal type in toString', () {
    expect(const BlobAccessDenied(type: 'forbidden').toString(), 'BlobAccessDenied(type: forbidden)');
  });
}
