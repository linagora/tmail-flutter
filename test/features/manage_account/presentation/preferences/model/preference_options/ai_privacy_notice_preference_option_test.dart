import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options/drive_attachment_preference_option.dart';

import '../../../../../../fixtures/preference_option_fixtures.dart';

void main() {
  const privacyNoticeUrl = 'https://example.com/privacy';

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

  tearDown(dotenv.clean);

  group('privacyNoticeUrl', () {
    for (final option in aiOptions) {
      test('${option.id} links the configured privacy notice', () {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});

        expect(option.privacyNoticeUrl, privacyNoticeUrl);
      });

      test('${option.id} links nothing when no privacy notice is configured', () {
        dotenv.testLoad();

        expect(option.privacyNoticeUrl, isNull);
      });

      test('${option.id} links nothing when the privacy notice is not http(s)', () {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': 'javascript:alert(1)'});

        expect(option.privacyNoticeUrl, isNull);
      });
    }

    for (final option in otherOptions) {
      test('${option.id} SHOULD NOT link the privacy notice, even when configured', () {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});

        expect(option.privacyNoticeUrl, isNull);
      });
    }
  });
}
