import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:tmail_ui_user/main/utils/privacy_notice_url.dart';

part 'privacy_notice_url_provider.g.dart';

/// Privacy notice from the ecosystem `privacyNoticeUrl` key, the only source
/// a store build of the mobile apps can get per deployment.
@Riverpod(keepAlive: true)
class PrivacyNoticeEcosystemUrlNotifier
    extends _$PrivacyNoticeEcosystemUrlNotifier {
  @override
  String? build() => null;

  void setUrl(String? url) => state = validPrivacyNoticeUrl(
        url,
        source: 'linagora-ecosystem privacyNoticeUrl',
      );
}

/// Privacy notice linked from the AI preferences: the ecosystem one, else
/// `PRIVACY_NOTICE_URL` from `env.file`.
@riverpod
String? privacyNoticeUrl(Ref ref) =>
    ref.watch(privacyNoticeEcosystemUrlProvider) ?? AppConfig.privacyNoticeUrl;
