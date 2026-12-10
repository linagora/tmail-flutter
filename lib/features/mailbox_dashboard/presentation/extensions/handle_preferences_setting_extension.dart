
import 'package:server_settings/server_settings/capability_server_settings.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:server_settings/server_settings/tmail_server_settings_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/ai_scribe/setup_ai_needs_action_setting_extension.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/save_language_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/bindings/preferences_interactors_bindings.dart';
import 'package:tmail_ui_user/features/server_settings/domain/usecases/get_server_setting_interactor.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/main/error/capability_validator.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

extension HandlePreferencesSettingExtension on MailboxDashBoardController {

  bool get isServerSettingsCapabilitySupported {
    if (accountId.value == null || sessionCurrent == null) return false;

    return capabilityServerSettings.isSupported(
      sessionCurrent!,
      accountId.value!,
    );
  }

  void injectPreferencesBindings() {
    if (isServerSettingsCapabilitySupported) {
      PreferencesInteractorsBindings().dependencies();
      getServerSettingInteractor = getBinding<GetServerSettingInteractor>();
      saveLanguageInteractor = getBinding<SaveLanguageInteractor>();
    }
  }

  void getServerSetting() {
    if (accountId.value == null || getServerSettingInteractor == null) return;

    consumeState(getServerSettingInteractor!.execute(accountId.value!));
  }

  void applyServerSettings(TMailServerSettingOptions options) {
    _cacheServerSettings(options);
    isSenderImportantFlagEnabled.value = options.isDisplaySenderPriority;
    setupAINeedsActionSetting(options: options);
  }

  void _cacheServerSettings(TMailServerSettingOptions options) {
    final currentAccountId = accountId.value;
    if (currentAccountId == null) return;

    getBinding<ServerSettingsCache>()?.storeUnlessFresh(currentAccountId, options);
  }
}
