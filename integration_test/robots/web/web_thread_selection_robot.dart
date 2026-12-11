import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/top_bar_thread_selection.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../utils/wait_for_condition.dart';
import '../thread_selection_robot.dart';
import 'web_selection_trace.dart';

/// Web desktop selects through the tile checkbox and acts from the top bar,
/// neither of which carries a key, so both are found by their tooltip.
class WebThreadSelectionRobot extends ThreadSelectionRobot {
  WebThreadSelectionRobot(super.$);

  @override
  Future<void> selectEmailWithSubject(String subject) async {
    final tile = $(EmailTileBuilder)
        .which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject);
    final checkbox = tile.$(find.byTooltip(AppLocalizations().notSelected));
    final trace = WebSelectionTrace($, subject);
    logSelectionState('before tap', subject);
    try {
      trace.start();
      trace.logController('before tap', tile: tile);
      trace.logHitTest(checkbox);
      await checkbox.tap();
      await $.pump();
      logSelectionState('after tap', subject);
      trace.logController('after tap');
      await waitForCondition(
        () => tile.$(find.byTooltip(AppLocalizations().selected)).exists,
        reason: 'Email "$subject" was not selected',
      );
    } catch (_) {
      logSelectionMiss(subject, 1);
      logSelectionState('timed out', subject);
      trace.logController('timed out');
      rethrow;
    } finally {
      trace.stop();
    }
  }

  // Rect per tile exposes a layout shift between the tap and the check.
  // Never throws: a failing log must not fail the scenario.
  void logSelectionState(String phase, String subject) {
    try {
      final tiles = $(EmailTileBuilder).evaluate().map((element) {
        final email = (element.widget as EmailTileBuilder).presentationEmail;
        final box = element.renderObject;
        final rect = box is RenderBox && box.hasSize && box.attached
            ? box.localToGlobal(Offset.zero) & box.size
            : null;
        return '${email.subject}:selected=${email.isSelected}:rect=$rect';
      }).toList();
      debugPrintSynchronously(
        '[SELECT $phase] subject="$subject" '
        'notSelectedTooltips=${find.byTooltip(AppLocalizations().notSelected).evaluate().length} '
        'selectedTooltips=${find.byTooltip(AppLocalizations().selected).evaluate().length} '
        'tiles=$tiles',
      );
    } catch (error) {
      debugPrintSynchronously('[SELECT $phase] log failed: $error');
    }
  }

  @protected
  @override
  int countEmailTiles(bool Function(PresentationEmail email) test) => $(EmailTileBuilder)
      .which<EmailTileBuilder>((tile) => test(tile.presentationEmail))
      .evaluate()
      .length;

  @override
  Future<void> tapStarSelectedEmails() => _tapTopBarAction(AppLocalizations().star);

  @override
  Future<void> tapUnstarSelectedEmails() => _tapTopBarAction(AppLocalizations().un_star);

  Future<void> _tapTopBarAction(String tooltip) async {
    await $(TopBarThreadSelection).$(find.byTooltip(tooltip)).tap();
  }
}
