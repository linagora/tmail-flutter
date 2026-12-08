import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/top_bar_thread_selection.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

import '../thread_selection_robot.dart';

/// Web desktop selects through the tile checkbox and acts from the top bar,
/// neither of which carries a key, so both are found by their tooltip.
class WebThreadSelectionRobot extends ThreadSelectionRobot {
  WebThreadSelectionRobot(super.$);

  @protected
  @override
  Future<void> pressToSelect(String subject) => $(EmailTileBuilder)
      .which<EmailTileBuilder>((tile) => tile.presentationEmail.subject == subject)
      .$(find.byTooltip(AppLocalizations().notSelected))
      .tap();

  @protected
  @override
  List<PresentationEmail> tileEmails() => $(EmailTileBuilder)
      .evaluate()
      .map((element) => (element.widget as EmailTileBuilder).presentationEmail)
      .toList();

  @override
  Future<void> tapStarSelectedEmails() => _tapTopBarAction(AppLocalizations().star);

  @override
  Future<void> tapUnstarSelectedEmails() => _tapTopBarAction(AppLocalizations().un_star);

  Future<void> _tapTopBarAction(String tooltip) async {
    await $(TopBarThreadSelection).$(find.byTooltip(tooltip)).tap();
  }
}
