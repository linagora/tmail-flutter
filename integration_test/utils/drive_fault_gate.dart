import 'dart:convert';
import 'dart:io';

/// A rule added to the fault gate.
class DriveFaultRule {
  const DriveFaultRule(this.id);

  final String id;
}

/// Test-side control of scripts/drive-integration-test/fault-gate.py, the proxy
/// in front of Drive and JMAP. A rule matches a request (method, host, path
/// prefix, query pairs, body substring), counts every match in `hits`, and acts
/// on the first `times` matches: `status`, `hold` or `rewrite`.
class DriveFaultGate {
  DriveFaultGate() : _base = Uri.parse(const String.fromEnvironment('DRIVE_IT_GATE_URL'));

  final Uri _base;

  Future<DriveFaultRule> add(Map<String, Object?> rule) async {
    final answer = await _call('POST', '/__gate/rules', body: rule);
    return DriveFaultRule((answer.json! as Map<String, Object?>)['id']! as String);
  }

  Future<int> hits(DriveFaultRule rule) async => (await _state(rule))['hits']! as int;

  Future<bool> isHeld(DriveFaultRule rule) async => (await _state(rule))['held']! as bool;

  Future<void> release(DriveFaultRule rule) =>
      _call('POST', '/__gate/rules/${rule.id}/release', expect: 204);

  Future<void> reset() => _call('POST', '/__gate/reset', expect: 204);

  Future<Map<String, Object?>> _state(DriveFaultRule rule) async =>
      (await _call('GET', '/__gate/rules/${rule.id}', expect: 200)).json! as Map<String, Object?>;

  Future<({int status, Object? json})> _call(
    String method,
    String path, {
    Map<String, Object?>? body,
    int expect = 200,
  }) async {
    if (_base.host.isEmpty) throw StateError('DRIVE_IT_GATE_URL is not set');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.openUrl(method, _base.replace(path: path));
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      if (response.statusCode != expect) {
        throw HttpException('Gate $path returned ${response.statusCode}');
      }
      return (status: response.statusCode, json: text.isEmpty ? null : jsonDecode(text));
    } finally {
      client.close(force: true);
    }
  }
}
