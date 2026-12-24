import 'it_http_call.dart';

/// Test-side client of scripts/drive-integration-test/it-agent.py, which runs the host
/// scripts that reset the stack before a test and check Drive after it.
class DriveItAgent {
  DriveItAgent()
    : _base = itHelperUrl('DRIVE_IT_AGENT_URL', const String.fromEnvironment('DRIVE_IT_AGENT_URL'));

  final Uri _base;

  // Above the agent's worst case, a 10 s gate reset and three 180 s scripts.
  static const _timeout = Duration(seconds: 400);

  Future<void> reset() => itHttpCall(_base, 'POST', '/reset', expect: 204, timeout: _timeout);

  /// OIDC tokens of `user1`, as a login would get them.
  Future<Map<String, Object?>> session() async =>
      (await itHttpCall(_base, 'POST', '/session', timeout: _timeout)).json! as Map<String, Object?>;

  Future<void> verify(Iterable<String> lines, {required bool savesToDrive}) => itHttpCall(
    _base,
    'POST',
    savesToDrive ? '/verify' : '/verify-nothing-saved',
    text: lines.join('\n'),
    expect: 204,
    timeout: _timeout,
  );
}
