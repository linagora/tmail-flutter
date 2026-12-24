import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/session_end/drive_token_session_teardown.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';

class _RecordingRunner extends Fake implements WorkplaceAccessModeRunner {
  int clears = 0;

  @override
  void clearDriveToken() => clears++;
}

void main() {
  test('a session end clears the Drive token', () async {
    final runner = _RecordingRunner();
    final container = ProviderContainer.test(
      overrides: [workplaceAccessModeRunnerProvider.overrideWithValue(runner)],
    );
    final teardown = DriveTokenSessionTeardown(container);

    await teardown.onTeardown();

    expect(runner.clears, 1);
    expect(teardown.stage, SessionTeardownStage.storage);
  });
}
