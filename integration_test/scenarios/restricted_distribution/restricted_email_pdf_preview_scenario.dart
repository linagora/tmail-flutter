import 'dart:convert';

import 'package:model/upload/file_info.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';
import '../../provisioning/restricted_distribution_provisioner.dart';
import '../../resources/encrypted_pdf_resources.dart';

/// The in-app PDF preview exists on web only. It offers Print unless the email is restricted.
class RestrictedEmailPdfPreviewScenario extends BaseTestScenario {
  const RestrictedEmailPdfPreviewScenario(super.$, super.robots, {required this.hasDrLabel});

  final bool hasDrLabel;

  static const _subject = 'Signed contract attached';
  static const _provisioner = RestrictedDistributionProvisioner();

  @override
  Future<void> prepare() async {
    await super.prepare();
    if (hasDrLabel) {
      await _provisioner.enableFor(const String.fromEnvironment('USERNAME'));
    }
  }

  @override
  Future<void> runTestLogic() async {
    final pdfPreviewRobot = robots.emailRobot().pdfPreview;

    await robots.commonRobot().provisionEmail(
      [
        ProvisioningEmail(
          toEmail: const String.fromEnvironment('BASIC_AUTH_EMAIL'),
          subject: _subject,
          content: 'The contract is attached.',
          fileInfos: [
            FileBytesInfo(
              bytes: base64Decode(EncryptedPdfResources.base64),
              fileName: EncryptedPdfResources.fileName,
              type: 'application/pdf',
            ),
          ],
        ),
      ],
      refreshEmailView: false,
      requestReadReceipt: false,
    );
    await _provisioner.restrictEmails([_subject]);
    await robots.commonRobot().refreshEmailList();
    await $.pumpAndSettle();

    await robots.threadRobot().openEmailWithSubject(_subject);
    // Print is hidden while the status is unknown, so wait for the status to settle first.
    final emailAssertion = robots.emailRobot().assertion;
    if (hasDrLabel) {
      await emailAssertion.expectRestrictedDistributionBannerVisible();
    } else {
      await emailAssertion.expectForwardButtonVisible();
    }
    await pdfPreviewRobot.openAttachment();
    await pdfPreviewRobot.submitPassword(EncryptedPdfResources.password);
    await pdfPreviewRobot.assertion.expectPdfOpened();
    pdfPreviewRobot.assertion.expectPrintOffered(isOffered: !hasDrLabel);
  }
}
