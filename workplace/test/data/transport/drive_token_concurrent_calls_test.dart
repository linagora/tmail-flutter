import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/datasource_impl/workplace_datasource_impl.dart';
import 'package:workplace/data/datasource_impl/workplace_drive_datasource_impl.dart';
import 'package:workplace/data/repository_impl/workplace_repository_impl.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/data/workplace_dio.dart';
import 'package:workplace/domain/entity/bridge_policy.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/drive_upload_request.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';
import 'package:workplace/domain/entity/workplace_action_config.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_request_context.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/domain/entity/workplace_upload_file_spec.dart';
import 'package:workplace/domain/entity/workplace_upload_source.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';
import 'package:workplace/domain/usecase/workplace_closure_call.dart';

final _platformUrl = Uri.parse('https://platform.example.com');

const _reference = DriveAttachmentReference(accountId: 'a', emailId: 'e', blobId: 'b');

/// Every intent the app creates, by its Drive action.
final _intents = <String, WorkplaceIntentConfig>{
  'LOOKUP': const WorkplaceLookupIntentConfig([_reference]),
  'UPLOAD': WorkplaceUploadIntentConfig(DriveUploadRequest(
    url: Uri.parse('https://mail.example.com/blob'),
    name: 'report.pdf',
    reference: _reference,
  )),
  'MOVE': const WorkplaceMoveIntentConfig(fileIds: ['file-1']),
  'PICK': const WorkplacePickIntentConfig(
    addAsLink: WorkplaceActionConfig(label: 'Link'),
    theme: WorkplaceTheme.light,
  ),
};

/// The oversize attachment upload, which is not an intent.
const _file = 'FILE';

/// cozy-stack as Mail sees it: accepts only the last token it issued.
class _FakeStack implements HttpClientAdapter {
  String? _accepted;

  /// The ID token of each exchange, in order.
  final exchanges = <String>[];

  /// The tokens each action was sent with, in order.
  final sent = <String, List<String>>{};

  /// What an exchange waits for; an error fails it.
  Future<void> exchangeGate = Future.value();

  /// What the answer to an action waits for.
  final answerGates = <String, Future<void>>{};

  void expireToken() => _accepted = null;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      options.uri.path.endsWith('/auth/token_exchange') ? _exchange(options) : _serve(options);

  Future<ResponseBody> _exchange(RequestOptions options) async {
    exchanges.add((options.data as Map)['id_token'] as String);
    final token = 'drive-${exchanges.length}';
    try {
      await exchangeGate;
    } catch (_) {
      return _json(500, {});
    }
    _accepted = token;
    return _json(200, {'access_token': token});
  }

  Future<ResponseBody> _serve(RequestOptions options) async {
    final isIntent = options.uri.path.endsWith('/intents');
    final action = isIntent ? _actionOf(options) : _file;
    final token = (options.headers['Authorization'] as String).substring('Bearer '.length);
    sent.putIfAbsent(action, () => []).add(token);
    final isAccepted = token == _accepted;
    await answerGates[action];
    if (isAccepted) return _json(200, isIntent ? _intentBody : _fileBody);
    return isIntent ? _json(403, {}) : _json(400, {'error': 'Expired token'});
  }

  String _actionOf(RequestOptions options) {
    final body = jsonDecode(jsonEncode(options.data)) as Map<String, dynamic>;
    return body['data']['attributes']['action'] as String;
  }

  static const _intentBody = {
    'data': {
      'id': 'intent-1',
      'attributes': {
        'action': 'PICK',
        'type': 'files',
        'permissions': ['GET'],
        'services': [
          {'slug': 'drive', 'href': 'https://drive.example.com/intent'},
        ],
      },
    },
  };

  static const _fileBody = {
    'data': {'id': 'file-1'},
  };

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

class _BytesSource implements WorkplaceUploadSource {
  @override
  Object? get requestData => 'bytes';

  @override
  Map<String, dynamic> get dioExtra => const {};
}

/// The app's shared runner and repository over [_FakeStack].
class _DriveApp {
  _DriveApp(this._oidcToken);

  final String Function() _oidcToken;
  final _repository = WorkplaceRepositoryImpl(
    WorkplaceDataSourceImpl(),
    WorkplaceDriveDataSourceImpl(),
  );

  late final runner = WorkplaceAccessModeRunner(
    exchangeTokenInteractor: ExchangeDriveTokenInteractor(_repository),
    oidcTokenGetter: _oidcToken,
    oidcRefreshTrigger: () async => null,
    isBridgeAvailable: () => false,
  );

  Future<void> call(String action) => runner.run<void>(
        _platformUrl,
        WorkplaceClosureCall(
          BridgePolicy.never,
          (mode) => action == _file ? _uploadFile(mode) : _createIntent(mode, action),
        ),
      );

  Future<void> _createIntent(WorkplaceAccessMode mode, String action) => _repository.createIntent(
        platformUrl: _platformUrl,
        accessMode: mode,
        config: _intents[action]!,
      );

  Future<void> _uploadFile(WorkplaceAccessMode mode) => _repository.uploadFile(
        context: WorkplaceRequestContext(platformUrl: _platformUrl, accessMode: mode),
        spec: WorkplaceUploadFileSpec(
          fileName: 'report.pdf',
          mimeType: 'application/pdf',
          fileSize: 5,
          source: _BytesSource(),
        ),
      );
}

/// The real runner, executor and data sources together: Drive refuses a token
/// that several calls hold at once.
void main() {
  final everyAction = [..._intents.keys, _file];
  final isTokenFailure = throwsA(isA<WorkplaceTokenUnavailableException>());

  late Dio originalDio;
  late _FakeStack stack;
  late String oidcToken;
  late _DriveApp app;

  setUp(() async {
    originalDio = WorkplaceDio.instance;
    stack = _FakeStack();
    WorkplaceDio.setInstance(Dio()..httpClientAdapter = stack);
    oidcToken = 'oidc-1';
    app = _DriveApp(() => oidcToken);
    // Every test starts with a stored token that Drive no longer accepts.
    await app.call('LOOKUP');
    stack.sent.clear();
    stack.expireToken();
  });

  tearDown(() => WorkplaceDio.setInstance(originalDio));

  test('calls refused together renew once and are each re-sent once', () async {
    final exchange = Completer<void>();
    stack.exchangeGate = exchange.future;

    final calls = Future.wait(everyAction.map(app.call));
    await pumpEventQueue();
    exchange.complete();
    await calls;

    expect(stack.exchanges, hasLength(2));
    expect(stack.sent, {for (final action in everyAction) action: ['drive-1', 'drive-2']});
  });

  test('a call that starts during a renewal waits for it', () async {
    final exchange = Completer<void>();
    stack.exchangeGate = exchange.future;

    final refused = app.call('LOOKUP');
    await pumpEventQueue();
    final started = app.call('MOVE');
    await pumpEventQueue();
    exchange.complete();
    await Future.wait([refused, started]);

    expect(stack.exchanges, hasLength(2));
    expect(stack.sent, {
      'LOOKUP': ['drive-1', 'drive-2'],
      'MOVE': ['drive-2'],
    });
  });

  test('a call refused after the renewal takes the renewed token', () async {
    final slowAnswer = Completer<void>();
    stack.answerGates['UPLOAD'] = slowAnswer.future;

    final slow = app.call('UPLOAD');
    await app.call('LOOKUP');
    slowAnswer.complete();
    await slow;

    expect(stack.exchanges, hasLength(2));
    expect(stack.sent['UPLOAD'], ['drive-1', 'drive-2']);
  });

  test('a failed renewal fails every waiting call, and the next call recovers', () async {
    final exchange = Completer<void>();
    stack.exchangeGate = exchange.future;

    final failures = Future.wait([
      for (final action in everyAction) expectLater(app.call(action), isTokenFailure),
    ]);
    await pumpEventQueue();
    exchange.completeError(StateError('exchange failed'));
    await failures;
    expect(stack.exchanges, hasLength(2));
    expect(stack.sent, {for (final action in everyAction) action: ['drive-1']});

    stack.exchangeGate = Future.value();
    await app.call('MOVE');

    expect(stack.exchanges, hasLength(3));
    expect(stack.sent['MOVE'], ['drive-1', 'drive-3']);
  });

  test('a session that ends during a renewal re-sends nothing and leaves the next one alone',
      () async {
    final oldExchange = Completer<void>();
    stack.exchangeGate = oldExchange.future;
    final ended = Future.wait([
      for (final action in ['LOOKUP', _file]) expectLater(app.call(action), isTokenFailure),
    ]);
    await pumpEventQueue();

    app.runner.clearDriveToken();
    oidcToken = 'oidc-2';
    final nextExchange = Completer<void>();
    stack.exchangeGate = nextExchange.future;
    final next = app.call('MOVE');
    await pumpEventQueue();
    oldExchange.complete();
    await ended;
    final joined = app.call('PICK');
    await pumpEventQueue();
    nextExchange.complete();
    await Future.wait([next, joined]);

    expect(stack.exchanges, ['oidc-1', 'oidc-1', 'oidc-2']);
    expect(stack.sent, {
      'LOOKUP': ['drive-1'],
      _file: ['drive-1'],
      'MOVE': ['drive-3'],
      'PICK': ['drive-3'],
    });
  });
}
