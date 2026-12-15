import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu/popup_menu_item_action_widget.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';

import '../../base/core_robot.dart';
import '../../utils/wait_for_condition.dart';
import '../abstract/abstract_thread_hover_menu_robot.dart';
import 'web_hover_tap.dart';

class WebThreadHoverMenuRobot extends CoreRobot implements AbstractThreadHoverMenuRobot {
  WebThreadHoverMenuRobot(super.$);

  @override
  Future<void> openMoreActionsMenuOfEmail(String subject) async {
    final tile = $(EmailTileBuilder).which<EmailTileBuilder>(
      (view) => view.presentationEmail.subject == subject,
    );
    await webHoverThenTap(
      $,
      tile,
      tile.$(const ValueKey(UiKeys.emailTileMoreActionsButton)),
    );
  }

  @override
  Future<void> closeMoreActionsMenu() async {
    // The popup can ignore Escape, but a tap outside it, here in the window corner, always closes it.
    await $.tester.tapAt(const Offset(1, 1));
    await $.pumpAndSettle();
    await waitForCondition(
      () => !$(PopupMenuItemActionWidget).exists,
      reason: 'the more menu to close',
    );
  }
}
