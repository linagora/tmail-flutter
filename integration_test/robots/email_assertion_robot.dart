import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labels/extensions/label_extension.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_subject_widget.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_item_context_menu.dart';
import 'package:tmail_ui_user/features/labels/presentation/widgets/label_widget.dart';

import '../base/core_robot.dart';
import '../utils/wait_for_condition.dart';
import 'abstract/abstract_email_assertion_robot.dart';

class EmailAssertionRobot extends CoreRobot
    implements AbstractEmailAssertionRobot {
  EmailAssertionRobot(super.$);

  @override
  Future<void> expectLabelPickerVisible() async {
    await $.waitUntilVisible($(const ValueKey(UiKeys.addLabelToEmailModal)));
  }

  @override
  Future<void> expectLabelShownOnEmailSubject(String labelDisplayName) async {
    final labelOnSubject = $(EmailSubjectWidget).$(LabelWidget).which<LabelWidget>(
      (widget) => widget.label.safeDisplayName == labelDisplayName,
    );
    await waitForCondition(() => labelOnSubject.evaluate().isNotEmpty);
  }

  @override
  Future<void> expectSentByLineVisible(String senderEmail) async {
    final sentByLine = $(const Key(UiKeys.emailSentByLine)).$(
      find.textContaining(senderEmail),
    );
    await waitForCondition(() => sentByLine.evaluate().isNotEmpty);
  }

  // The checks below use evaluate(): on web the email view and its popup menu are not hit-testable.
  @override
  Future<void> expectRestrictedDistributionBannerVisible() async {
    await waitForCondition(() => $(const ValueKey(UiKeys.restrictedDistributionBanner)).evaluate().isNotEmpty);
  }

  @override
  Future<void> expectRestrictedDistributionBannerAboveSubject() async {
    final banner = $(const ValueKey(UiKeys.restrictedDistributionBanner));
    final subject = $(EmailSubjectWidget);
    await waitForCondition(() => banner.evaluate().isNotEmpty && subject.evaluate().isNotEmpty);
    expect($.tester.getTopLeft(banner).dy, lessThan($.tester.getTopLeft(subject).dy));
  }

  @override
  Future<void> expectRestrictedDistributionBannerHidden() async {
    await waitForCondition(() => $(EmailSubjectWidget).evaluate().isNotEmpty);
    expect($(const ValueKey(UiKeys.restrictedDistributionBanner)).evaluate(), isEmpty);
  }

  @override
  Future<void> expectForwardButtonHidden() async {
    await waitForCondition(() => $(#reply_email_button).evaluate().isNotEmpty);
    expect($(#forward_email_button).evaluate(), isEmpty);
  }

  @override
  Future<void> expectForwardButtonVisible() async {
    await waitForCondition(() => $(#forward_email_button).evaluate().isNotEmpty);
  }

  @override
  Future<void> expectEditAsNewHiddenInMoreMenu() async {
    await waitForCondition(
      () => $(#markAsUnread_action).evaluate().isNotEmpty || $(#markAsRead_action).evaluate().isNotEmpty,
    );
    expect($(#editAsNewEmail_action).evaluate(), isEmpty);
  }

  @override
  Future<void> expectLabelPickerOffersOnly(List<String> labelDisplayNames) async {
    final items = $(LabelItemContextMenu);
    await waitForCondition(() => items.evaluate().isNotEmpty);
    final offered = $.tester
        .widgetList<LabelItemContextMenu>(items)
        .map((item) => item.label.safeDisplayName)
        .toList();
    expect(offered, labelDisplayNames);
  }

  @override
  Future<void> expectLabelRemovableOnEmailSubject(String labelDisplayName) async {
    expect((await _subjectLabelChip(labelDisplayName)).actionWidget, isNotNull);
  }

  @override
  Future<void> expectLabelNotRemovableOnEmailSubject(String labelDisplayName) async {
    expect((await _subjectLabelChip(labelDisplayName)).actionWidget, isNull);
  }

  Future<LabelWidget> _subjectLabelChip(String labelDisplayName) async {
    final chip = $(EmailSubjectWidget).$(LabelWidget).which<LabelWidget>(
      (widget) => widget.label.safeDisplayName == labelDisplayName,
    );
    await waitForCondition(() => chip.evaluate().isNotEmpty);
    return $.tester.widget<LabelWidget>(chip);
  }
}
