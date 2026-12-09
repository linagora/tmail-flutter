import 'package:core/utils/platform_info.dart';
import 'package:get/get.dart';
import 'package:model/account/authentication_type.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';

/// Web basic auth keeps one login copy per tab; a user sign out must invalidate
/// the others. OIDC tabs share the identity provider session instead.
class RevokeOtherTabsSessionPrepare implements SessionPrepareHandler {
  const RevokeOtherTabsSessionPrepare();

  @override
  String get name => 'revokeOtherTabs';

  @override
  Set<SessionEndTrigger> get triggers => SessionEndTrigger.values.toSet();

  @override
  Future<void> onPrepare(SessionEndContext context) async {
    if (!PlatformInfo.isWeb) return;
    final authenticationType = Get.find<AuthorizationInterceptors>().authenticationType;
    if (authenticationType == AuthenticationType.oidc) return;
    Get.find<CachingManager>().revokeOtherTabs();
  }
}

/// A user sign out drops the mail cached for the account.
class MailCacheSessionPrepare implements SessionPrepareHandler {
  const MailCacheSessionPrepare();

  @override
  String get name => 'mailCache';

  @override
  Set<SessionEndTrigger> get triggers => const {SessionEndTrigger.userSignOut};

  @override
  Future<void> onPrepare(SessionEndContext context) async {
    if (context.session == null || context.accountId == null) return;
    await Get.find<CachingManager>().clearMailDataCached();
  }
}
