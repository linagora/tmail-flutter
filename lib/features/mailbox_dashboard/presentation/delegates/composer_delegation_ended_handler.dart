import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/carry_over_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/handle_mobile_auto_save_extension.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/delegation_ended_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/open_and_close_composer_extension.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

/// Reopens every composer of the ended mailbox in the user's own one. Nothing is saved on the server.
class ComposerDelegationEndedHandler implements DelegationEndedHandler {
  const ComposerDelegationEndedHandler();

  @override
  Future<AfterDelegationLeft?> beforeLeave(AccountId endedAccountId) async {
    final dashboard = getBinding<MailboxDashBoardController>();
    if (dashboard == null) return null;

    // Read now: once the ended account is gone, the snapshot of the mobile composer is no longer reachable.
    final clearMobileSnapshot = _mobileComposer()?.composerMobileSnapshotClearer();
    final carried = await _carryOver(dashboard, endedAccountId);
    if (carried.isEmpty) {
      // A lost mobile composer is already counted, so its snapshot must not warn again.
      await clearMobileSnapshot?.call();
      return null;
    }

    return (showsMine) => _reopen(dashboard, carried, showsMine, clearMobileSnapshot);
  }

  /// Input stays enabled during the awaits, so a composer opened on the ended account meanwhile is carried over too.
  Future<List<CarriedOverComposer>> _carryOver(MailboxDashBoardController dashboard, AccountId endedAccountId) async {
    final carried = <CarriedOverComposer>[];
    final tried = <ComposerController>{};
    var pending = _openComposers(dashboard, endedAccountId);
    while (pending.isNotEmpty) {
      for (final composer in pending) {
        tried.add(composer);
        try {
          carried.add(await composer.carryOverToAnotherAccount());
        } catch (error, stackTrace) {
          // This composer then closes like before and counts as lost.
          logError(
            'ComposerDelegationEndedHandler::beforeLeave: ${error.runtimeType}',
            exception: error,
            stackTrace: stackTrace,
          );
        }
      }
      pending = [
        for (final composer in _openComposers(dashboard, endedAccountId))
          // A composer opened after the user picked another mailbox stays there.
          if (composer.composerAccountId == endedAccountId && !tried.contains(composer)) composer,
      ];
    }
    return carried;
  }

  Future<DelegationEndedHandling> _reopen(
    MailboxDashBoardController dashboard,
    List<CarriedOverComposer> carried,
    ShowsMine showsMine,
    ClearComposerSnapshot? clearMobileSnapshot,
  ) async {
    final reopened = <CarriedOverComposer>[];
    // Its controller would be deleted under the reopened composer.
    final routeGone = PlatformInfo.isWeb || await _untilLeftComposerRouteIsGone(showsMine);
    if (!routeGone) logWarning('ComposerDelegationEndedHandler::_reopen: left composer route still open');
    for (final composer in routeGone ? carried : const <CarriedOverComposer>[]) {
      // The user may switch mailbox or sign out while the left route closes.
      if (!showsMine()) break;
      dashboard.openComposer(composer.arguments);
      reopened.add(composer);
    }
    // Reopened or counted as lost, no restore reads it, and the ended-account sweep would count it lost again.
    await clearMobileSnapshot?.call();
    return DelegationEndedHandling(
      keptComposerCount: reopened.length,
      droppedAttachmentNames: [for (final composer in reopened) ...composer.droppedAttachmentNames],
    );
  }

  static const _routeGonePoll = Duration(milliseconds: 50);
  // A dialog left over the route keeps it open past its pop animation.
  // shortcut: a route still open after 10 s counts its composers as lost, give the phone ComposerController its own tag to drop this wait.
  static const _routeGoneTimeout = Duration(seconds: 10);

  /// The left route's controller is removed only when its pop animation ends, and a route pushed before would share it.
  Future<bool> _untilLeftComposerRouteIsGone(ShowsMine showsMine) async {
    var waited = Duration.zero;
    while (Get.isRegistered<ComposerController>()) {
      if (waited >= _routeGoneTimeout || !showsMine()) return false;
      await Future.delayed(_routeGonePoll);
      waited += _routeGonePoll;
    }
    return true;
  }

  /// The mobile composer route closes on any switch, so it is carried over whatever its account.
  List<ComposerController> _openComposers(MailboxDashBoardController dashboard, AccountId endedAccountId) => [
        for (final view in dashboard.composerManager.composers.values)
          if (view.controller.composerAccountId == endedAccountId) view.controller,
        ?_mobileComposer(),
      ];

  /// A mobile composer is its own route, whose controller is registered without a tag while it is open.
  ComposerController? _mobileComposer() =>
      Get.isRegistered<ComposerController>() ? Get.find<ComposerController>() : null;
}
