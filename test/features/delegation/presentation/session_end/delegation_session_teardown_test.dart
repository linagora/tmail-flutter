import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/main/bindings/session_end/session_end_bindings.dart';

class _FailingAccountSwitch extends AccountSwitchNotifier {
  @override
  void endSession() => throw StateError('account switch already disposed');
}

class _RecordingWriter implements ActiveAccountWriter {
  int clears = 0;

  @override
  void applySession(Session session) {}

  @override
  void clear() => clears++;
}

void main() {
  test('a logout forgets the shown account even when ending the account switch fails', () async {
    final container = ProviderContainer(
      overrides: [
        accountSwitchProvider.overrideWith(_FailingAccountSwitch.new),
      ],
    );
    addTearDown(container.dispose);
    final writer = _RecordingWriter();
    Get.put<ActiveAccountWriter>(writer);
    addTearDown(Get.reset);
    SessionEndBindings(container: container).dependencies();
    final registry = Get.find<SessionEndRegistry>();
    final sessionStage = SessionEndRegistry();
    registry.teardownHandlers
        .where((handler) => handler.stage == SessionTeardownStage.session)
        .forEach(sessionStage.registerTeardown);

    await sessionStage.teardown();

    expect(writer.clears, 1);
  });
}
