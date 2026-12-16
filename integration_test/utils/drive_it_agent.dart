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

  Future<void> verify(Iterable<String> lines, {required bool savesToDrive}) => itHttpCall(
    _base,
    'POST',
    savesToDrive ? '/verify' : '/verify-nothing-saved',
    text: lines.join('\n'),
    expect: 204,
    timeout: _timeout,
  );
}
