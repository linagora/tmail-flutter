import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options/drive_attachment_preference_option.dart';

import '../../../../../../fixtures/preference_option_fixtures.dart';

void main() {
  final aiOptions = <PreferenceOption>[
    AILabelCategorizationPreferenceOption(FakeUpdateServerSettingInteractor()),
    AIScribePreferenceOption(FakeUpdateLocalSettingsInteractor()),
  ];

  final otherOptions = <PreferenceOption>[
    ReadReceiptPreferenceOption(FakeUpdateServerSettingInteractor()),
    SenderPriorityPreferenceOption(FakeUpdateServerSettingInteractor()),
    ThreadPreferenceOption(FakeUpdateLocalSettingsInteractor()),
    SpamReportPreferenceOption(FakeUpdateLocalSettingsInteractor()),
    LabelPreferenceOption(FakeUpdateLocalSettingsInteractor()),
    DriveAttachmentPreferenceOption(FakeUpdateLocalSettingsInteractor()),
  ];

  group('linksPrivacyNotice', () {
    for (final option in aiOptions) {
      test('${option.id} links the privacy notice', () {
        expect(option.linksPrivacyNotice, isTrue);
      });
    }

    for (final option in otherOptions) {
      test('${option.id} SHOULD NOT link the privacy notice', () {
        expect(option.linksPrivacyNotice, isFalse);
      });
    }
  });
}
