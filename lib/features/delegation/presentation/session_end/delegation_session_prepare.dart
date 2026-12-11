import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/delegation/presentation/cleanup_ended_delegations.dart';
import 'package:tmail_ui_user/features/delegation/presentation/utils/sign_in_email_link.dart';

/// A forced logout keeps the page for the same user; a sign out must not hand
/// it to the next one on this tab.
class SignInEmailLinkSessionPrepare implements SessionPrepareHandler {
  const SignInEmailLinkSessionPrepare();

  @override
  String get name => 'signInEmailLink';

  @override
  Set<SessionEndTrigger> get triggers => const {SessionEndTrigger.userSignOut};

  @override
  Future<void> onPrepare(SessionEndContext context) async => discardSignInEmailLink();
}

/// Removes the delegated composer snapshots of the user; personal ones stay.
class DelegatedSnapshotsSessionPrepare implements SessionPrepareHandler {
  const DelegatedSnapshotsSessionPrepare();

  @override
  String get name => 'delegatedSnapshots';

  @override
  Set<SessionEndTrigger> get triggers => SessionEndTrigger.values.toSet();

  @override
  Future<void> onPrepare(SessionEndContext context) async {
    final session = context.session;
    final accountId = context.accountId;
    if (session == null || accountId == null) return;
    await removeDelegatedComposerSnapshotsOnLogout(
      session: session,
      personalAccountId: accountId,
    );
  }
}
