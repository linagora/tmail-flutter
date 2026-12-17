import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem_handler.dart';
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
  void onEcosystemLoaded(LinagoraEcosystem ecosystem) =>
      _setUrl(ecosystem.privacyNoticeUrl);

  @override
  void onEcosystemCleared() => _setUrl(null);

  void _setUrl(String? url) =>
      _ref.read(privacyNoticeEcosystemUrlProvider.notifier).setUrl(url);
}
