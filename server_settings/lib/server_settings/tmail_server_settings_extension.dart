
import 'package:server_settings/server_settings/tmail_server_settings.dart';

extension TmailServerSettingsExtension on TMailServerSettingOptions {
  bool get isDisplaySenderPriority => displaySenderPriority ?? true;

  bool get isAlwaysReadReceipts => alwaysReadReceipts ?? false;

  bool get isAILabelCategorizationEnabled => aiLabelCategorizationEnabled ?? false;

  bool get isSendingAnonymouslyAsTeam => sendAnonymouslyAsTeam ?? false;

  TMailServerSettingOptions withSendAnonymouslyAsTeam(bool value) {
    return TMailServerSettingOptions(
      alwaysReadReceipts: alwaysReadReceipts,
      displaySenderPriority: displaySenderPriority,
      language: language,
      aiLabelCategorizationEnabled: aiLabelCategorizationEnabled,
      sentryUserOptIn: sentryUserOptIn,
      sendAnonymouslyAsTeam: value,
    );
  }
}
