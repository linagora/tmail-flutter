import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegation_session_cleanup.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

/// Ends the account switch and forgets the shown account, so the next user
/// never starts on the previous one. Needs no widget context.
class DelegationSessionTeardown implements SessionTeardownHandler {
  const DelegationSessionTeardown(this._container);

  final ProviderContainer _container;

  @override
  String get name => 'delegation';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.session;

  @override
  Future<void> onTeardown() async {
    endDelegationSession(_container);
    getBinding<ActiveAccountWriter>()?.clear();
  }
}
