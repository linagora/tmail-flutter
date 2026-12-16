import 'it_http_call.dart';

/// Test-side client of scripts/drive-integration-test/it-agent.py, which runs the host
/// scripts that reset the stack before a test and check Drive after it.
class DriveItAgent {
  DriveItAgent() : _base = Uri.parse(const String.fromEnvironment('DRIVE_IT_AGENT_URL'));

  final Uri _base;

  Future<void> reset() => itHttpCall(_base, 'POST', '/reset', expect: 204, timeout: const Duration(seconds: 400));

  Future<void> verify(Iterable<String> lines) =>
      itHttpCall(_base, 'POST', '/verify', text: lines.join('\n'), expect: 204, timeout: const Duration(seconds: 400));
}
