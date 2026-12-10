import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';

import '../base/core_robot.dart';
import 'abstract/abstract_composer_team_sender_robot.dart';

typedef ComposerControllerFinder = ComposerController? Function();

class ComposerTeamSenderRobot extends CoreRobot
    implements AbstractComposerTeamSenderRobot {
  final ComposerControllerFinder _findComposerController;

  ComposerTeamSenderRobot(super.$, this._findComposerController);

  // The From picker differs per layout, so the identity is picked through the controller like the web signature robot does.
  @override
  Future<void> selectIdentity(String identityName) async {
    final controller = _findComposerController();
    if (controller == null) throw StateError('No composer controller');
    final identity = controller.listFromIdentities
        .firstWhere((item) => item.name == identityName);
    await controller.onChangeIdentity(identity);
    await $.pumpAndTrySettle();
  }

  @override
  Future<void> setSendAnonymously(bool anonymously) async {
    final controller = _findComposerController();
    if (controller == null) throw StateError('No composer controller');
    if (controller.isSendingAnonymously.value == anonymously) return;
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
    await $(const Key(UiKeys.sendAnonymouslyPopupItem)).tap();
    await $.pumpAndSettle();
  }
}
