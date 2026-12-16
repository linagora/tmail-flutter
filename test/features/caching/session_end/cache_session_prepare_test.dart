import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:model/account/authentication_type.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/session_end/cache_session_prepare.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';

class _Interceptors extends Fake implements AuthorizationInterceptors {
  _Interceptors(this.authenticationType);

  @override
  final AuthenticationType authenticationType;
}

class _CachingManager extends Fake implements CachingManager {
  int revokes = 0;

  @override
  void revokeOtherTabs() => revokes++;
}

void main() {
  late _CachingManager cachingManager;
  const context = SessionEndContext(trigger: SessionEndTrigger.userSignOut);

  Future<void> prepareWith(AuthenticationType type) {
    Get.put<AuthorizationInterceptors>(_Interceptors(type));
    return const RevokeOtherTabsSessionPrepare().onPrepare(context);
  }

  setUp(() {
    cachingManager = Get.put<CachingManager>(_CachingManager()) as _CachingManager;
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    Get.reset();
  });

  group('RevokeOtherTabsSessionPrepare', () {
    test('revokes the other tabs on web with basic auth', () async {
      PlatformInfo.isTestingForWeb = true;

      await prepareWith(AuthenticationType.basic);

      expect(cachingManager.revokes, 1);
    });

    test('leaves the other tabs on web with OIDC', () async {
      PlatformInfo.isTestingForWeb = true;

      await prepareWith(AuthenticationType.oidc);

      expect(cachingManager.revokes, 0);
    });

    test('does nothing on mobile', () async {
      await prepareWith(AuthenticationType.basic);

      expect(cachingManager.revokes, 0);
    });
  });
}
