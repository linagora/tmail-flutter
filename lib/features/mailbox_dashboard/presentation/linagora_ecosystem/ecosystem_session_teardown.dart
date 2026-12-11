import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/linagora_ecosystem_handler_registry.dart';

/// Clears what the ecosystem fed its handlers (Drive attachment, Workplace FQDN
/// fallback, Scribe, Sentry), even when no dashboard is mounted to dispose.
class EcosystemSessionTeardown implements SessionTeardownHandler {
  const EcosystemSessionTeardown(this._container);

  final ProviderContainer _container;

  @override
  String get name => 'linagoraEcosystem';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.session;

  @override
  Future<void> onTeardown() async {
    _container.read(linagoraEcosystemHandlerRegistryProvider).dispatchCleared();
  }
}
