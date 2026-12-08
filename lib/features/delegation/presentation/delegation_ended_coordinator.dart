import 'package:core/utils/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_view.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';

typedef DelegationLeave = ({int lostComposerCount, bool couldNotReturnToMine});

final delegationEndedCoordinatorProvider = Provider<DelegationEndedCoordinator>(DelegationEndedCoordinator.new);

/// Leaves a shown delegated mailbox that the session no longer lists. See ADR-0114 §Revocation.
class DelegationEndedCoordinator {
  final Ref _ref;

  const DelegationEndedCoordinator(this._ref);

  Future<AccountSwitchResult?> _returnToMine(ActiveAccount endedAccount, AccountSwitchView view) async {
    if (_shownAccountId != endedAccount.accountId) return null;
    return _ref
        .read(accountSwitchProvider.notifier)
        .switchTo(endedAccount.personalAccountId, view, closesOpenComposer: true);
  }

  bool _couldNotReturnToMine(AccountSwitchResult? result, ActiveAccount endedAccount) =>
      result is AccountSwitchFailed ||
      result is AccountSwitchTimedOut ||
      // A switch started by the user meanwhile refuses this one and may never leave the ended mailbox.
      (result is AccountSwitchRefused && _shownAccountId == endedAccount.accountId) ||
      // A cancelled switch to mine falls back to mine from cache. A sign-out meanwhile drops the reload anyway.
      result is AccountSwitchCancelled;

  /// The dashboard must not keep the ended mailbox's folders under mine once the session is applied.
  Future<void> _fallBackToMine(ActiveAccount endedAccount, AccountSwitchView view) async {
    try {
      await _returnToMine(endedAccount, view);
    } catch (error, stackTrace) {
      logError('DelegationEndedCoordinator::_fallBackToMine: ${error.runtimeType}', exception: error, stackTrace: stackTrace);
    }
  }

  /// Closes the composers of the ended mailbox: revoking access cuts the user off from its mail, so none moves to mine.
  Future<DelegationLeave?> leave(ActiveAccount endedAccount, StaleGuard isStale) async {
    final view = _ref.read(dashboardAccountSwitchViewProvider)();
    if (view == null) return null;
    try {
      final lostComposerCount = await view.closeComposers(endedAccount.accountId);
      // A sign-out during the close must not switch the account of the next login.
      if (isStale()) return null;
      // A mailbox picked by the user during the close wins over the return to their own one.
      final result = await _returnToMine(endedAccount, view);
      return (
        lostComposerCount: lostComposerCount,
        couldNotReturnToMine: _couldNotReturnToMine(result, endedAccount),
      );
    } catch (error, stackTrace) {
      // The session is still applied, so the ended account is dropped and only the error toast shows.
      logError('DelegationEndedCoordinator::leave: ${error.runtimeType}', exception: error, stackTrace: stackTrace);
      if (!isStale()) await _fallBackToMine(endedAccount, view);
      return (lostComposerCount: 0, couldNotReturnToMine: true);
    }
  }

  AccountId? get _shownAccountId => _ref.read(activeAccountProvider)?.accountId;
}
