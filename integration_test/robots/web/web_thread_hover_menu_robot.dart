import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';

import '../../base/core_robot.dart';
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
}
