import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/top_bar_thread_selection.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../../utils/wait_for_condition.dart';
import '../thread_selection_robot.dart';

/// Web desktop selects through the tile checkbox and acts from the top bar,
/// neither of which carries a key, so both are found by their tooltip.
class WebThreadSelectionRobot extends ThreadSelectionRobot {
  WebThreadSelectionRobot(super.$);

  @override
  Future<void> selectEmailWithSubject(String subject) async {
    final tile = $(EmailTileBuilder)
        .which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject);
    final checkbox = tile.$(find.byTooltip(AppLocalizations().notSelected));
    try {
      _logSelection('BEFORE', subject, () => _checkboxState(checkbox));
      await checkbox.tap();
      // Patrol already pumps after the tap.
      _logSelection('AFTER', subject, () => 'selectedTiles=$_selectedTileCount');
      await waitForCondition(
        () => tile.$(find.byTooltip(AppLocalizations().selected)).exists,
        reason: 'Email "$subject" was not selected',
      );
    } catch (_) {
      logSelectionMiss(subject, 1);
      _logSelection('FAILURE', subject, _overlayWidgetState);
      rethrow;
    }
  }

  int get _selectedTileCount => countEmailTiles((email) => email.isSelected);

  String _checkboxState(Finder checkbox) {
    final count = checkbox.evaluate().length;
    final counts = 'checkboxes=$count selectedTiles=$_selectedTileCount';
    if (count == 0) return '$counts rect=none hitTestable=false topHit=none';

    final hitTestable = checkbox.hitTestable();
    final canHit = hitTestable.evaluate().isNotEmpty;
    final tester = $.tester;
    final rect = tester.getRect(canHit ? hitTestable.first : checkbox.first);
    final topHit = tester.hitTestOnBinding(rect.center).path.firstOrNull;
    return '$counts rect=$rect hitTestable=$canHit '
        'topHit=${topHit?.target.runtimeType ?? 'none'}';
  }

  String _overlayWidgetState() {
    final overlayType = RegExp(r'Overlay|Dialog|Toast|ModalBarrier|SnackBar');
    final types = find.byWidgetPredicate(
      (widget) => overlayType.hasMatch(widget.runtimeType.toString()),
    ).evaluate().map((element) => element.widget.runtimeType).toSet();
    return 'overlayTypes=${types.length} widgets=[${types.take(8).join(',')}]';
  }

  void _logSelection(String stage, String subject, String Function() details) {
    final prefix = '[SELECT $stage] subject="$subject"';
    try {
      debugPrintSynchronously('$prefix ${details()}');
    } catch (_) {
      debugPrintSynchronously('$prefix diagnosticsUnavailable=true');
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
