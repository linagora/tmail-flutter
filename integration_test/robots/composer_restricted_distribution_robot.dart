import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_composer_restricted_distribution_robot.dart';

class ComposerRestrictedDistributionRobot extends CoreRobot
    implements AbstractComposerRestrictedDistributionRobot {
  ComposerRestrictedDistributionRobot(super.$);

  static const _option = Key(UiKeys.composerRestrictedDistributionItem);
  static const _chip = Key(UiKeys.composerRestrictedDistributionChip);

  @override
  Future<void> openMoreMenu() async {
    await $(const Key(UiKeys.composerMoreButton)).tap();
    await $.pumpAndSettle();
  }

  @override
  Future<void> tapRestrictedDistributionOption() async {
    await $(_option).tap();
    await $.pumpAndSettle();
  }

  @override
  Future<void> expectOptionHidden() async {
    // The option is also hidden while the status loads, so assert only once the account is known to lack the label.
    final container = ProviderScope.containerOf($.tester.element(find.byType(MaterialApp)), listen: false);
    await waitForCondition(
      () => container.read(restrictedDistributionStatusProvider) == RestrictedDistributionStatus.off,
      reason: 'the restricted distribution status to settle',
    );
    // The menu is open once its last item, Save as template, is built.
    await waitForCondition(() => $(const Key(UiKeys.saveTemplatePopupItem)).exists);
    expect($(_option), findsNothing);
  }

  @override
  Future<void> expectChipVisible() =>
      waitForCondition(() => $(_chip).exists, reason: 'the restricted distribution chip');

  @override
  Future<void> expectChipHidden() =>
      waitForCondition(() => !$(_chip).exists, reason: 'no restricted distribution chip');
}
