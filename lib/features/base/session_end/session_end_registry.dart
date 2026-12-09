import 'package:core/utils/app_logger.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';

/// Every feature registers what it must forget when a session ends, so logout
/// never needs to know the features. Handlers are listed in `SessionEndBindings`.
///
/// One failing handler never stops the others: a half-cleared session is
/// worse than a logged failure.
class SessionEndRegistry {
  final List<SessionPrepareHandler> _prepareHandlers = [];
  final List<SessionTeardownHandler> _teardownHandlers = [];

  List<SessionPrepareHandler> get prepareHandlers =>
      List.unmodifiable(_prepareHandlers);

  List<SessionTeardownHandler> get teardownHandlers =>
      List.unmodifiable(_teardownHandlers);

  void registerPrepare(SessionPrepareHandler handler) =>
      _prepareHandlers.add(handler);

  void registerTeardown(SessionTeardownHandler handler) =>
      _teardownHandlers.add(handler);

  /// Runs in registration order: a later step may rely on an earlier one.
  Future<void> prepare(SessionEndContext context) async {
    for (final handler in _prepareHandlers) {
      if (!handler.triggers.contains(context.trigger)) continue;
      await _guard(handler.name, () => handler.onPrepare(context));
    }
  }

  Future<void> teardown() async {
    for (final stage in SessionTeardownStage.values) {
      await Future.wait(
        _teardownHandlers
            .where((handler) => handler.stage == stage)
            .map((handler) => _guard(handler.name, handler.onTeardown)),
      );
    }
  }

  Future<void> _guard(String name, Future<void> Function() run) async {
    try {
      await run();
    } catch (error, stackTrace) {
      logWarning(
        'SessionEndRegistry: $name failed: $error\n$stackTrace',
      );
    }
  }
}
