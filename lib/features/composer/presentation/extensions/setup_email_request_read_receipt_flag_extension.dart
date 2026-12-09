
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:server_settings/server_settings/tmail_server_settings_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/team_mailbox_sender_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_preferences_setting_extension.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/get_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

extension SetupEmailRequestReadReceiptFlagExtension on ComposerController {

  void setupEmailRequestReadReceiptFlag(ComposerArguments arguments) {
    if (_restoresComposerCache) {
      hasRequestReadReceipt.value = arguments.hasRequestReadReceipt ?? false;
      isSendingAnonymously.value = arguments.isSendingAnonymously ?? false;
    } else if (currentEmailActionType == EmailActionType.editSendingEmail) {
      hasRequestReadReceipt.value = arguments.sendingEmail?.email.hasRequestReadReceipt ?? false;
      isSendingAnonymously.value = isSentAnonymouslyFromTeam(arguments.sendingEmail?.email);
    }

    if (!mailboxDashBoardController.isServerSettingsCapabilitySupported) {
      return;
    }

    getServerSetting(
      hasUnknownRestoredAnonymity: _restoresComposerCache && arguments.isSendingAnonymously == null,
    );
  }

  Future<void> getServerSetting({bool hasUnknownRestoredAnonymity = false}) async {
    // Server settings stay on mine (ADR-0114); never the shown delegated account.
    final accountId = mailboxDashBoardController.accountId.value;
    if (accountId == null) return;

    final settingOption = await _readServerSettingOption(accountId);
    if (settingOption == null) return;

    isSendingAnonymouslyByDefault = settingOption.isSendingAnonymouslyAsTeam;
    if (_keepsRestoredOptions) {
      // A composer cached by an older version holds no anonymity choice to keep.
      if (hasUnknownRestoredAnonymity) isSendingAnonymously.value = isSendingAnonymouslyByDefault;
      return;
    }

    final userChangedEmail = await hasUserChangedComposingEmail();
    // The signed-in user is the Sender in every view, so this preference applies to a delegated account too.
    // A late default may hide the user's name, never reveal it against an anonymity choice made meanwhile.
    if (!isSendingAnonymously.value) {
      isSendingAnonymously.value = isSendingAnonymouslyByDefault;
    }
    if (_appliesMyReadReceiptPreference) {
      hasRequestReadReceipt.value = settingOption.isAlwaysReadReceipts;
    }
    if (!userChangedEmail) initEmailDraftHash();
  }

  bool get _restoresComposerCache =>
      currentEmailActionType == EmailActionType.reopenComposerBrowser ||
      currentEmailActionType == EmailActionType.restoreComposerFromPersistentCache;

  bool get _keepsRestoredOptions => const {
    EmailActionType.reopenComposerBrowser,
    EmailActionType.restoreComposerFromPersistentCache,
    EmailActionType.editSendingEmail,
    EmailActionType.editDraft,
  }.contains(currentEmailActionType);

  // My read-receipt preference never applies to mail sent from a delegated account.
  bool get _appliesMyReadReceiptPreference =>
      currentEmailActionType != EmailActionType.editAsNewEmail &&
      mailboxDashBoardController.shownAccountCapabilities.canApplyMyComposerSettings;

  Future<TMailServerSettingOptions?> _readServerSettingOption(AccountId accountId) async {
    final cache = getBinding<ServerSettingsCache>();
    final cached = cache?.freshOptionsOf(accountId);
    if (cached != null) return cached;

    final resultState = await getServerSettingInteractor.execute(accountId).last;
    final uiState = resultState.fold((failure) => failure, (success) => success);
    if (uiState is! GetServerSettingSuccess) return null;

    cache?.storeUnlessFresh(accountId, uiState.settingOption);
    return uiState.settingOption;
  }
}
