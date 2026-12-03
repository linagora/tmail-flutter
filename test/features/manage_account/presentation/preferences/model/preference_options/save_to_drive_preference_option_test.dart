import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/save_to_drive_config.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options/save_to_drive_preference_option.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';

import '../../../../../../fixtures/delegation_fixtures.dart';
import '../../../../../../fixtures/preference_option_fixtures.dart';

void main() {
  const fqdn = 'workplace.example.com';
  final context = preferencesContext(localSettings: PreferencesSetting.initial());
  late FakeUpdateLocalSettingsInteractor interactor;

  SaveToDrivePreferenceOption makeOption({
    String? workplace = fqdn,
    bool hasCapability = true,
    bool hasAccount = true,
  }) {
    final container = ProviderContainer(
      overrides: [workplaceFqdnProvider.overrideWith((ref) => workplace)],
    );
    addTearDown(container.dispose);
    if (hasAccount) {
      final session = DelegationFixtures.sessionWithBobCapabilities(
        {},
        myExtraCapabilities: {
          if (hasCapability)
            SessionExtensions.linagoraUnauthenticatedBlobAccessCapability,
        },
      );
      container.read(activeAccountProvider.notifier).applySession(session);
    }
    return SaveToDrivePreferenceOption(interactor, container: container);
  }

  setUp(() {
    interactor = FakeUpdateLocalSettingsInteractor();
  });

  test('the setting is experimental and defaults to off', () {
    final option = makeOption();

    expect(option.id, 'save-to-drive');
    expect(option.isExperimental, isTrue);
    expect(option.isEnabled(context), isFalse);
  });

  test('the setting reads the stored value and toggling persists its inverse', () async {
    final option = makeOption();
    final enabledContext = preferencesContext(
      localSettings: PreferencesSetting([SaveToDriveConfig(isEnabled: true)]),
    );

    expect(option.isEnabled(enabledContext), isTrue);
    await option.toggle(currentValue: true, context: enabledContext).drain<void>();
    expect(interactor.captured, SaveToDriveConfig(isEnabled: false));
    await option.toggle(currentValue: false, context: context).drain<void>();
    expect(interactor.captured, SaveToDriveConfig(isEnabled: true));
  });

  test('the setting is available when the active account has the capability and FQDN', () {
    expect(makeOption().isAvailable(context), isTrue);
  });

  test('the setting is unavailable without an active account or its capability', () {
    expect(makeOption(hasAccount: false).isAvailable(context), isFalse);
    expect(makeOption(hasCapability: false).isAvailable(context), isFalse);
  });

  test('the setting is unavailable for a missing or empty FQDN', () {
    expect(makeOption(workplace: null).isAvailable(context), isFalse);
    expect(makeOption(workplace: '').isAvailable(context), isFalse);
  });
}
