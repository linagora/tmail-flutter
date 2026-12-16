import 'package:core/utils/sentry/sentry_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:tmail_ui_user/features/base/sentry_session_cleanup.dart';
import 'package:tmail_ui_user/features/base/session_end/sentry_session_teardown.dart';

class _Cleanup implements SentrySessionCleanup {
  int calls = 0;

  @override
  Future<void> clearForSessionEnd() async => calls++;
}

void main() {
  setUp(() {
    SentryManager.instance
      ..setSentryReportingConsent(true)
      ..setUser(SentryUser(id: 'alice'));
  });

  tearDown(() {
    SentryManager.instance
      ..clearUser()
      ..setSentryReportingConsent(null);
    Get.reset();
  });

  test('forgets the Sentry user when no session cleanup is bound', () async {
    await const SentrySessionTeardown().onTeardown();

    expect(SentryManager.instance.userForScope, isNull);
  });

  test('hands the session end to the bound cleanup', () async {
    final cleanup = Get.put<SentrySessionCleanup>(_Cleanup()) as _Cleanup;

    await const SentrySessionTeardown().onTeardown();

    expect(cleanup.calls, 1);
  });
}
