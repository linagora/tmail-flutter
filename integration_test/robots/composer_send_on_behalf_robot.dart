import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/delegate_sender_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_composer_send_on_behalf_robot.dart';
import 'abstract/abstract_composer_sent_by_assertion_robot.dart';
import 'composer_sent_by_assertion_robot.dart';
import 'composer_team_sender_robot.dart';

class ComposerSendOnBehalfRobot extends CoreRobot implements AbstractComposerSendOnBehalfRobot {
  final ComposerControllerFinder _findComposerController;

  @override
  final AbstractComposerSentByAssertionRobot assertion;

  ComposerSendOnBehalfRobot(super.$, this._findComposerController) : assertion = ComposerSentByAssertionRobot($);

  @override
  Future<void> setSendOnBehalf(bool onBehalf) async {
    // The More menu offers the choice only once the owner's rule says I may send as them.
    await waitForCondition(
      () => _findComposerController()?.canChooseSendOnBehalf == true,
      reason: 'The owner should let me choose how to send',
    );
    if (_findComposerController()!.isSendOnBehalfChosen == onBehalf) return;
    final tabletButton = $(const Key(UiKeys.sendOnBehalfButton));
    if (tabletButton.exists) {
      // The native tablet bottom bar has the toggle and no More menu.
      await tabletButton.tap();
    } else {
      await _chooseFromMoreMenu();
    }
    await $.pumpAndSettle();
  }

  Future<void> _chooseFromMoreMenu() async {
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
    await $(const Key(UiKeys.sendOnBehalfPopupItem)).tap();
  }

  @override
  Future<void> expectOnlyOnBehalf() async {
    // The controller state, since a missing menu item also passes while the rule is still loading.
    await waitForCondition(
      () => _findComposerController()?.delegatedSendMode?.right == DelegateSendRight.onBehalfOnly,
      reason: 'The owner should let me send only on their behalf',
    );
  }
}
