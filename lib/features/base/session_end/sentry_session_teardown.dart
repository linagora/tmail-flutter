import 'package:core/utils/sentry/sentry_manager.dart';
import 'package:tmail_ui_user/features/base/sentry_session_cleanup.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

/// Detaches the user from Sentry before the account data it could describe goes.
class SentrySessionTeardown implements SessionTeardownHandler {
  const SentrySessionTeardown();

  @override
  String get name => 'sentry';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.observability;

  @override
  Future<void> onTeardown() async {
    final sentrySessionCleanup = getBinding<SentrySessionCleanup>();
    if (sentrySessionCleanup == null) {
      SentryManager.instance.clearUser();
      return;
    }
    await sentrySessionCleanup.clearForSessionEnd();
  }
}
