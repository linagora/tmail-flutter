import 'package:core/utils/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem_identifier.dart';
import 'package:tmail_ui_user/main/providers/privacy_notice/privacy_notice_url_provider.dart';

/// Feeds the ecosystem privacy notice to the AI preferences.
///
/// Takes the registry's provider-scoped [Ref], like
/// `WorkplaceFqdnEcosystemHandler`, because `onEcosystemCleared` can run from
/// another widget's `dispose()`.
class PrivacyNoticeEcosystemHandler implements LinagoraEcosystemHandler {
  final Ref _ref;

  const PrivacyNoticeEcosystemHandler({required Ref ref}) : _ref = ref;

  @override
  void onEcosystemLoaded(LinagoraEcosystem ecosystem) {
    final url = ecosystem.privacyNoticeUrl;
    if (url == null && _hasPrivacyNoticeKey(ecosystem)) {
      logWarning(
        'PrivacyNoticeEcosystemHandler: linagora-ecosystem privacyNoticeUrl must be a non-blank string, no link is shown',
        webConsoleEnabled: true,
      );
    }
    _setUrl(url);
  }

  @override
  void onEcosystemCleared() => _setUrl(null);

  bool _hasPrivacyNoticeKey(LinagoraEcosystem ecosystem) =>
      ecosystem.properties?.containsKey(
        LinagoraEcosystemIdentifier.privacyNoticeUrl,
      ) ??
      false;

  void _setUrl(String? url) =>
      _ref.read(privacyNoticeEcosystemUrlProvider.notifier).setUrl(url);
}
