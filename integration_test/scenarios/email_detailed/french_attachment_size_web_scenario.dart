import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

import '../../base/base_test_scenario.dart';
import '../../models/provisioning_email.dart';

class FrenchAttachmentSizeWebScenario extends BaseTestScenario {
  const FrenchAttachmentSizeWebScenario(super.$, super.robots);

  static const _subject = 'french attachment size';

  @override
  Future<void> runTestLogic() async {
    const email = String.fromEnvironment('BASIC_AUTH_EMAIL');
    final threadRobot = robots.threadRobot();
    // 23 bytes
    final attachment = await robots.commonRobot().prepareTxtFile('a' * 23);

    await provisionEmail(
      [
        ProvisioningEmail(
          toEmail: email,
          subject: _subject,
          content: _subject,
          fileInfos: [attachment],
        ),
      ],
      requestReadReceipt: false,
    );
    await threadRobot.openEmailWithSubject(_subject);

    await _changeLanguage(const Locale('fr', 'FR'));
    await expectViewVisible($('23 o'));
    await expectViewVisible($('Boîtes d\'équipe'));

    await _changeLanguage(const Locale('en', 'US'));
    await expectViewVisible($('23 B'));
    await expectViewVisible($(AppLocalizations().teamMailBoxes));
  }

  Future<void> _changeLanguage(Locale locale) async {
    LocalizationService.changeLocale(locale);
    await $.pumpAndSettle();
  }
}
