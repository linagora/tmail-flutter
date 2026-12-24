import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';

/// Forgets the Drive token, so the next session exchanges its own.
class DriveTokenSessionTeardown implements SessionTeardownHandler {
  const DriveTokenSessionTeardown(this._container);

  final ProviderContainer _container;

  @override
  String get name => 'driveToken';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.storage;

  @override
  Future<void> onTeardown() async =>
      _container.read(workplaceAccessModeRunnerProvider).clearDriveToken();
}
