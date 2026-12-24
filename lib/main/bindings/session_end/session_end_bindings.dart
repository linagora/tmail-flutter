import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/sentry_session_teardown.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_registry.dart';
import 'package:tmail_ui_user/features/base/session_end/web_view_session_teardown.dart';
import 'package:tmail_ui_user/features/caching/session_end/cache_session_prepare.dart';
import 'package:tmail_ui_user/features/caching/session_end/cache_session_teardown.dart';
import 'package:tmail_ui_user/features/composer/presentation/session_end/attachment_keyword_session_teardown.dart';
import 'package:tmail_ui_user/features/composer/presentation/session_end/web_composer_session_prepare.dart';
import 'package:tmail_ui_user/features/delegation/presentation/session_end/delegation_session_prepare.dart';
import 'package:tmail_ui_user/features/delegation/presentation/session_end/delegation_session_teardown.dart';
import 'package:tmail_ui_user/features/login/presentation/session_end/credentials_session_teardown.dart';
import 'package:tmail_ui_user/features/login/presentation/session_end/oidc_user_info_session_teardown.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/ecosystem_session_teardown.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/session_end/language_session_teardown.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/session_end/drive_token_session_teardown.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

/// The one list of what a logout clears. A feature with session state adds its
/// handler here; logout itself never changes.
///
/// The only session-end code handed the provider container (ADR-0124): logout
/// runs from GetX controllers, sometimes with no widget context.
class SessionEndBindings extends Bindings {
  SessionEndBindings({ProviderContainer? container})
      : _container = container ?? appProviderContainer;

  final ProviderContainer _container;

  @override
  void dependencies() {
    final registry = SessionEndRegistry()
      // Before the server sign-out, in this order: composers close before the
      // mail cache goes.
      ..registerPrepare(const RevokeOtherTabsSessionPrepare())
      ..registerPrepare(const SignInEmailLinkSessionPrepare())
      ..registerPrepare(const WebComposerSessionPrepare())
      ..registerPrepare(const DelegatedSnapshotsSessionPrepare())
      ..registerPrepare(const MailCacheSessionPrepare())
      // After it, stage by stage, whatever ended the session.
      ..registerTeardown(DelegationSessionTeardown(_container))
      ..registerTeardown(const ActiveAccountSessionTeardown())
      ..registerTeardown(const OidcUserInfoSessionTeardown())
      ..registerTeardown(EcosystemSessionTeardown(_container))
      ..registerTeardown(const SentrySessionTeardown())
      // Before the caches: it drops the interceptors as the storage stage starts.
      ..registerTeardown(const CredentialsSessionTeardown())
      // After the credentials: no OIDC token is left to exchange again.
      ..registerTeardown(DriveTokenSessionTeardown(_container))
      ..registerTeardown(const CacheSessionTeardown())
      ..registerTeardown(const LanguageSessionTeardown())
      ..registerTeardown(const WebViewSessionTeardown())
      ..registerTeardown(const HiveCloseSessionTeardown())
      ..registerTeardown(const AttachmentKeywordSessionTeardown());
    Get.put<SessionEndRegistry>(registry, permanent: true);
  }
}
