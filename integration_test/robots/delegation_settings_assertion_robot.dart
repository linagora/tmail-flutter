import 'package:core/presentation/views/dialog/confirm_dialog_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/switch_label_button_widget.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/delegate_send_as_switch.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_delegation_settings_assertion_robot.dart';

class DelegationSettingsAssertionRobot extends CoreRobot
    implements AbstractDelegationSettingsAssertionRobot {
  DelegationSettingsAssertionRobot(super.$);

  @override
  Future<void> expectDelegatedToMeListed(String ownerAddress) async {
    await $(const ValueKey(UiKeys.delegatedToMeList)).$(ownerAddress).waitUntilVisible();
  }

  @override
  Future<void> expectNothingDelegatedToMe() async {
    await $(const ValueKey(UiKeys.delegatedToMeEmptyCard)).waitUntilVisible();
  }

  @override
  Future<void> expectNoOneHasAccessToMyMailbox() async {
    final addButton = $(const ValueKey(UiKeys.myDelegatesEmptyCard)).$(LinagoraEmptyCard.actionKey);
    await addButton.waitUntilVisible();
    expect($.tester.widget<LinagoraButton>(addButton).onPressed, isNotNull);
  }

  @override
  Future<void> expectDelegateSendAs(String delegateAddress, {required bool sendAs}) async {
    final toggle = $(DelegateSendAsSwitch.keyFor(delegateAddress));
    await waitForCondition(
      () {
        final shown = toggle.evaluate().map((element) => element.widget).whereType<SwitchLabelButtonWidget>();
        return shown.length == 1 && shown.single.isActive == sendAs && shown.single.onSwitchAction != null;
      },
      reason: 'Send as me of $delegateAddress should settle on $sendAs',
    );
  }

  @override
  Future<void> expectMyDelegatesListed(List<String> delegateAddresses) async {
    final list = $(const ValueKey(UiKeys.myDelegatesList));
    for (final address in delegateAddresses) {
      await list.$(address).waitUntilVisible();
    }
    final addButton = $(const ValueKey(UiKeys.myDelegatesAddButton));
    await addButton.waitUntilVisible();
    expect($.tester.widget<LinagoraButton>(addButton).onPressed, isNotNull);
  }

  @override
  Future<void> expectAddDelegatesSubmitEnabled(bool isEnabled) async {
    final submit = $(const ValueKey(UiKeys.addDelegatesSubmitButton));
    await submit.waitUntilExists();
    expect($.tester.widget<ConfirmDialogButton>(submit).onTapAction != null, isEnabled);
  }
}
