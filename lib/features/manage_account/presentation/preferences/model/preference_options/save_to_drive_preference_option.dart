import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/save_to_drive_config.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';

class SaveToDrivePreferenceOption extends LocalPreferenceOption {
  SaveToDrivePreferenceOption(
    super.updateLocalSettingsInteractor, {
    ProviderContainer? container,
  }) : _container = container ?? appProviderContainer;

  final ProviderContainer _container;

  @override
  String get id => 'save-to-drive';

  @override
  bool get isExperimental => true;

  @override
  String title(AppLocalizations l) => l.saveToDrive;

  @override
  String explanation(AppLocalizations l) => l.saveToDriveSettingExplanation;

  @override
  String toggleDescription(AppLocalizations l) => l.saveToDriveToggleDescription;

  @override
  bool isEnabled(PreferencesContext context) =>
      context.localSettings.saveToDriveConfig.isEnabled;

  @override
  bool isAvailable(PreferencesContext context) {
    final account = _container.read(activeAccountProvider);
    final supportsCapability = account?.supportsCapability(
          SessionExtensions.linagoraUnauthenticatedBlobAccessCapability,
        ) ??
        false;
    final fqdn = _container.read(workplaceFqdnProvider);
    return supportsCapability && fqdn != null && fqdn.isNotEmpty;
  }

  @override
  SaveToDriveConfig buildConfig({required bool enabled}) =>
      SaveToDriveConfig(isEnabled: enabled);
}
