import 'package:core/utils/platform_info.dart';

import '../../base/base_test_scenario.dart';
import '../../mixin/provisioning_label_scenario_mixin.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';

class RestrictedLabelNotAssignableScenario extends BaseTestScenario
    with ProvisioningLabelScenarioMixin {
  const RestrictedLabelNotAssignableScenario(super.$, super.robots);

  static const _subject = 'Supplier shortlist for the next quarter';
  static const _restrictedLabelName = RestrictedDistributionProvisioner.labelDisplayName;
  static const _workLabelName = 'Work';
  static const _provisioner = RestrictedDistributionProvisioner();

  @override
  Future<void> prepare() async {
    await super.prepare();
    await _provisioner.enableFor(const String.fromEnvironment('USERNAME'));
  }

  @override
  Future<void> runTestLogic() async {
    final commonRobot = robots.commonRobot();
    final emailRobot = robots.emailRobot();

    await commonRobot.waitForMailboxReady();
    await provisionLabelsByDisplayNames([_workLabelName]);
    await commonRobot.provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: _subject,
          content: 'Names stay inside the purchasing team.',
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await _provisioner.restrictEmails([_subject]);
    await commonRobot.refreshEmailList();
    await $.pumpAndSettle();

    await robots.threadRobot().openEmailWithSubject(_subject);
    await emailRobot.assertion.expectLabelNotRemovableOnEmailSubject(_restrictedLabelName);

    await emailRobot.label.openLabelPicker();
    await emailRobot.assertion.expectLabelPickerOffersOnly([_workLabelName]);
    await emailRobot.label.selectLabel(_workLabelName);
    await emailRobot.assertion.expectLabelRemovableOnEmailSubject(_workLabelName);

    await _expectOnlyOrdinaryLabelHasSidebarActions();
  }

  Future<void> _expectOnlyOrdinaryLabelHasSidebarActions() async {
    // Phones show the email full screen and the labels in a drawer.
    if (PlatformInfo.isMobile) {
      await robots.emailRobot().onTapBackButton();
      await robots.threadRobot().openMailbox();
    }
    final menu = robots.mailboxMenuRobot();
    final restrictedLabel = menu.labelItemByName(_restrictedLabelName);
    await menu.label.ensureLabelReady(restrictedLabel);
    await menu.assertion.expectLabelActionsNotOffered(restrictedLabel);
    final workLabel = menu.labelItemByName(_workLabelName);
    await menu.label.ensureLabelReady(workLabel);
    await menu.assertion.expectLabelActionsOffered(workLabel);
  }
}
