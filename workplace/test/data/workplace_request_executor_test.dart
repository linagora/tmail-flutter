import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/datasource_impl/workplace_request_executor.dart';
import 'package:workplace/data/workplace_dio.dart';
import 'package:workplace/domain/entity/drive_token_lease.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';

import '../test_utils/bearer_mode.dart';
import '../test_utils/capturing_logger.dart';

typedef _Reply = ({int status, Object body});

/// Captures each request; answers [replies] in order, then an empty success.
class _CaptureAdapter implements HttpClientAdapter {
  RequestOptions? captured;
  final replies = <_Reply>[];
  final sent = <RequestOptions>[];
  bool offline = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future? cancelFuture,
  ) async {
    captured = options;
    sent.add(options);
    if (offline) {
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
    }
    final reply = replies.isEmpty ? (status: 200, body: {'ok': true}) : replies.removeAt(0);
    return ResponseBody.fromString(
      jsonEncode(reply.body),
      reply.status,
      headers: {
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const executor = WorkplaceRequestExecutor();
  late Dio originalDio;
  late _CaptureAdapter adapter;

  WorkplaceRequestContext contextOf(WorkplaceAccessMode mode) => WorkplaceRequestContext(
        platformUrl: Uri.parse('https://platform.example.com/base?lang=fr'),
        accessMode: mode,
      );

  WorkplaceRequestContext bearer(String token) => contextOf(bearerMode(token));

  setUp(() {
    originalDio = WorkplaceDio.instance;
    adapter = _CaptureAdapter();
    WorkplaceDio.setInstance(Dio()..httpClientAdapter = adapter);
  });

  tearDown(() => WorkplaceDio.setInstance(originalDio));

  group('WorkplaceRequestExecutor::bearer::', () {
    test('appends encoded segments after the platform path and merges query params', () async {
      await executor.send(
        context: bearer('tok'),
        route: const WorkplaceRequestRoute(
          method: 'POST',
          pathSegments: ['files', 'io.cozy.apps/mail'],
          queryParameters: {'Type': 'file'},
        ),
      );

      final options = adapter.captured!;
      expect(options.method, equals('POST'));
      expect(options.uri.path, equals('/base/files/io.cozy.apps%2Fmail'));
      expect(
        options.uri.queryParameters,
        equals({'lang': 'fr', 'Type': 'file', 'force_session_id': 'true'}),
      );
    });

    test('skips the empty segment of a trailing-slash platform URL', () async {
      await executor.send(
        context: WorkplaceRequestContext(
          platformUrl: Uri.parse('https://platform.example.com/base/'),
          accessMode: bearerMode('tok'),
        ),
        route: const WorkplaceRequestRoute(method: 'GET', pathSegments: ['apps']),
      );

      expect(adapter.captured!.uri.path, equals('/base/apps'));
    });

    test('sends the bearer token with the body headers and extra', () async {
      await executor.send(
        context: bearer('tok'),
        route: const WorkplaceRequestRoute(method: 'GET', pathSegments: ['apps', 'drive']),
        body: const WorkplaceRequestBody(headers: {'X-Test': '1'}, extra: {'k': 'v'}),
      );

      final options = adapter.captured!;
      expect(options.headers['Authorization'], equals('Bearer tok'));
      expect(options.headers['X-Test'], equals('1'));
      expect(options.extra['k'], equals('v'));
    });

    test('forwards the send progress, cancel token and timeout', () async {
      void onSendProgress(int sent, int total) {}
      final ProgressCallback progress = onSendProgress;
      final cancelToken = CancelToken();
      const timeout = Duration(minutes: 5);

      await executor.send(
        context: bearer('tok'),
        route: const WorkplaceRequestRoute(method: 'PUT', pathSegments: ['files']),
        transfer: WorkplaceRequestTransfer(
          onSendProgress: progress,
          cancelToken: cancelToken,
          timeout: timeout,
        ),
      );

      final options = adapter.captured!;
      expect(options.onSendProgress, same(progress));
      expect(options.cancelToken, same(cancelToken));
      expect(options.sendTimeout, equals(timeout));
      expect(options.receiveTimeout, equals(timeout));
    });

    test('keeps the WorkplaceDio timeouts when the transfer sets none', () async {
      const defaultTimeout = Duration(seconds: 10);
      WorkplaceDio.setInstance(
        Dio(BaseOptions(sendTimeout: defaultTimeout, receiveTimeout: defaultTimeout))
          ..httpClientAdapter = adapter,
      );

      await executor.send(
        context: bearer('tok'),
        route: const WorkplaceRequestRoute(method: 'GET', pathSegments: ['apps']),
      );

      final options = adapter.captured!;
      expect(options.sendTimeout, equals(defaultTimeout));
      expect(options.receiveTimeout, equals(defaultTimeout));
    });

    test('throws StateError on a blank token without sending', () async {
      await expectLater(
        executor.send(
          context: bearer('  '),
          route: const WorkplaceRequestRoute(method: 'GET', pathSegments: ['apps']),
        ),
        throwsStateError,
      );
      expect(adapter.captured, isNull);
    });
  });

  group('WorkplaceRequestExecutor::refused token::', () {
    const intents = WorkplaceRequestRoute(
      method: 'POST',
      pathSegments: ['intents'],
      forbiddenMeansStaleToken: true,
    );
    const files = WorkplaceRequestRoute(method: 'POST', pathSegments: ['files']);

    late List<String> renewedFor;

    setUp(() => renewedFor = []);

    WorkplaceAccessMode renewable() => bearerMode('old', renewer: (refused) async {
          renewedFor.add(refused);
          return 'new';
        });

    List<Object?> sentTokens() =>
        adapter.sent.map((options) => options.headers['Authorization']).toList();

    Future<dynamic> send(WorkplaceRequestRoute route, {Object? Function()? data}) =>
        executor.send(
          context: contextOf(renewable()),
          route: route,
          body: WorkplaceRequestBody(dataFactory: data),
        );

    final refusals = <String, (WorkplaceRequestRoute, _Reply)>{
      '403 on /intents': (intents, (status: 403, body: {})),
      '400 Expired token': (files, (status: 400, body: {'error': 'Expired token'})),
      '400 Invalid JWT token': (files, (status: 400, body: {'error': 'Invalid JWT token'})),
      '400 with a string body': (files, (status: 400, body: '{"error":"Expired token"}')),
    };
    refusals.forEach((name, refusal) {
      test('renews and re-sends once with a fresh body after $name', () async {
        final (route, reply) = refusal;
        adapter.replies.add(reply);
        var bodies = 0;

        final data = await send(route, data: () => {'n': ++bodies});

        expect(data, {'ok': true});
        expect(renewedFor, ['old']);
        expect(sentTokens(), ['Bearer old', 'Bearer new']);
        expect(adapter.sent.map((options) => options.data), [{'n': 1}, {'n': 2}]);
      });
    });

    test('logs the refusal and its status, never the token', () async {
      final logger = CapturingLogger.register();
      adapter.replies.add((status: 403, body: {}));

      await send(intents);

      expect(logger.messages, contains('Drive refused the token (403)'));
      expect(logger.messages, isNot(anyOf(contains('old'), contains('new'))));
    });

    test('a request refused again fails after two sends', () async {
      adapter.replies.addAll([(status: 403, body: {}), (status: 403, body: {})]);

      await expectLater(send(intents), throwsA(isA<DioException>()));
      expect(adapter.sent, hasLength(2));
      expect(renewedFor, ['old']);
    });

    final otherFailures = <String, (WorkplaceRequestRoute, _Reply)>{
      '403 outside /intents': (files, (status: 403, body: {})),
      'another 400': (files, (status: 400, body: {'error': 'Invalid name'})),
      'a 400 that is not JSON': (files, (status: 400, body: 'Expired token')),
      '401': (intents, (status: 401, body: {})),
    };
    otherFailures.forEach((name, failure) {
      test('does not renew on $name', () async {
        final (route, reply) = failure;
        adapter.replies.add(reply);

        await expectLater(send(route), throwsA(isA<DioException>()));
        expect(adapter.sent, hasLength(1));
        expect(renewedFor, isEmpty);
      });
    });

    test('does not renew on a dropped connection', () async {
      adapter.offline = true;

      await expectLater(send(intents), throwsA(isA<DioException>()));
      expect(adapter.sent, hasLength(1));
      expect(renewedFor, isEmpty);
    });

    /// A lease whose session ends once [isEnded] is true.
    WorkplaceAccessMode endingMode(bool Function() isEnded, void Function() onRenew) =>
        BearerTokenAccessMode(DriveTokenLease(
          'old',
          generation: 0,
          ensureCurrent: (_) {
            if (isEnded()) throw StateError('ended');
          },
          renewer: (_) async {
            onRenew();
            return 'new';
          },
        ));

    test('an ended session sends nothing', () async {
      await expectLater(
        executor.send(context: contextOf(endingMode(() => true, () {})), route: intents),
        throwsStateError,
      );
      expect(adapter.sent, isEmpty);
    });

    test('a session ending during the renewal is not re-sent', () async {
      var ended = false;
      adapter.replies.add((status: 403, body: {}));

      await expectLater(
        executor.send(
          context: contextOf(endingMode(() => ended, () => ended = true)),
          route: intents,
        ),
        throwsStateError,
      );
      expect(adapter.sent, hasLength(1));
    });

    test('later requests of the call send the renewed token', () async {
      final context = contextOf(renewable());
      adapter.replies.add((status: 403, body: {}));

      await executor.send(context: context, route: intents);
      await executor.send(context: context, route: files);

      expect(sentTokens(), ['Bearer old', 'Bearer new', 'Bearer new']);
    });

    test('asks for a JSON answer', () async {
      await send(files);

      expect(adapter.sent.single.headers['Accept'], 'application/json');
    });
  });
}
