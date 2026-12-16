import 'package:flutter/material.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_composer_sent_by_assertion_robot.dart';

class ComposerSentByAssertionRobot extends CoreRobot implements AbstractComposerSentByAssertionRobot {
  ComposerSentByAssertionRobot(super.$);

  @override
  Future<void> expectSentBy(String address) async {
    await waitForCondition(
      () => $(const Key(UiKeys.composerSentByRow)).$(address).exists,
      reason: 'The composer should show $address as Sent by',
    );
  }

  @override
  Future<void> expectSentByLocked() async {
    await waitForCondition(
      () => $(const Key(UiKeys.composerSentByRow)).$(const Key(UiKeys.composerSentByLockIcon)).exists,
      reason: 'The Sent by line should be locked',
    );
  }

  @override
  Future<void> expectNoSentBy() async {
    await waitForCondition(
      () => !$(const Key(UiKeys.composerSentByRow)).exists,
      reason: 'The composer should show no Sent by line',
    );
  }
}
