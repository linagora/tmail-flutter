import 'it_http_call.dart';

/// A rule added to the fault gate.
class DriveFaultRule {
  const DriveFaultRule(this.id);

  final String id;
}

/// Test-side control of scripts/drive-integration-test/fault-gate.py, the proxy
/// in front of Drive and JMAP. A rule matches a request (method, host, path
/// prefix, query pairs, body substring), counts every match in `hits`, and acts
/// on the first `times` matches: `status`, `hold` or `rewrite`. It also removes a
/// saved file from Drive, as a user would.
class DriveFaultGate {
  DriveFaultGate()
    : _base = itHelperUrl('DRIVE_IT_GATE_URL', const String.fromEnvironment('DRIVE_IT_GATE_URL'));

  final Uri _base;

  Future<DriveFaultRule> add(Map<String, Object?> rule) async {
    final answer = await itHttpCall(_base, 'POST', '/__gate/rules', body: rule);
    return DriveFaultRule((answer.json! as Map<String, Object?>)['id']! as String);
  }

  Future<int> hits(DriveFaultRule rule) async => (await _state(rule))['hits']! as int;

  Future<bool> isHeld(DriveFaultRule rule) async => (await _state(rule))['held']! as bool;

  Future<void> release(DriveFaultRule rule) =>
      itHttpCall(_base, 'POST', '/__gate/rules/${rule.id}/release', expect: 204);

  Future<void> reset() => itHttpCall(_base, 'POST', '/__gate/reset', expect: 204);

  Future<void> deleteDriveFile(String name) =>
      itHttpCall(_base, 'POST', '/__gate/drive/delete', query: {'name': name}, expect: 204);

  Future<Map<String, Object?>> _state(DriveFaultRule rule) async =>
      (await itHttpCall(_base, 'GET', '/__gate/rules/${rule.id}', expect: 200)).json! as Map<String, Object?>;
}
