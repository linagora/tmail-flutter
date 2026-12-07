part of 'unauthenticated_blob_access_api_test.dart';

Session _session({
  String? endpoint = _endpoint,
  int? maxObjects,
  int? maxCalls,
  Map<String, dynamic>? accountCapability = const <String, dynamic>{},
}) => Session.fromJson(
    {
      'capabilities': {
        _core: {'maxObjectsInSet': maxObjects, 'maxCallsInRequest': maxCalls},
        if (endpoint != null) _capability: {'endpoint': endpoint},
      },
      'accounts': {
        'delegated': {
          'name': 'Delegated',
          'isPersonal': false,
          'isReadOnly': false,
          'accountCapabilities': {if (accountCapability != null) _capability: accountCapability},
        },
      },
      'primaryAccounts': {'urn:ietf:params:jmap:mail': 'personal'},
      'username': 'personal@example.com',
      'apiUrl': 'https://jmap.example.com/jmap',
      'downloadUrl': _endpoint,
      'uploadUrl': _endpoint,
      'eventSourceUrl': _endpoint,
      'state': 'session-state',
    },
    converter: CapabilitiesConverter()
      ..addConverters(SessionExtensions.customMapCapabilitiesConverter),
  );

List<List<dynamic>> _calls(Map<String, dynamic> request) =>
    (request['methodCalls'] as List).cast<List<dynamic>>();

class _FakeHttpClient implements HttpClient {
  final requests = <Map<String, dynamic>>[];
  Map<String, dynamic>? created;
  Map<String, dynamic> notCreated = {};
  String? methodError;
  bool omitResponses = false;
  Object? failure;
  Completer<Map<String, dynamic>>? pending;
  CancelToken? cancelToken;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #post) return super.noSuchMethod(invocation);
    final request = invocation.namedArguments[#data] as Map<String, dynamic>;
    requests.add(request);
    cancelToken = invocation.namedArguments[#cancelToken] as CancelToken?;
    return pending?.future ?? _respond(request);
  }

  Future<Map<String, dynamic>> _respond(Map<String, dynamic> request) async {
    if (failure != null) throw failure!;
    return {
      'methodResponses': omitResponses ? <List<dynamic>>[] : [
        for (final call in _calls(request))
          [
            methodError == null ? call[0] : 'error',
            methodError == null ? _setResponse(call) : {'type': methodError},
            call[2],
          ],
      ],
      'sessionState': 'session-state',
    };
  }

  Map<String, dynamic> _setResponse(List<dynamic> call) {
    final arguments = call[1] as Map<String, dynamic>;
    final requested = arguments['create'] as Map<String, dynamic>;
    return {
      'accountId': arguments['accountId'],
      'created': created ?? {
        for (final id in requested.keys) id: {'token': _token},
      },
      'notCreated': notCreated,
    };
  }
}

class _RecordingLogHandler extends LogHandler {
  final messages = <String>[];

  @override
  void handle(LogRecord record) => messages.add(record.rawMessage);
}
