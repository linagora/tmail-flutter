import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/attachment_keyword_config_manager.dart';

/// Forgets the attachment keywords loaded for the account.
class AttachmentKeywordSessionTeardown implements SessionTeardownHandler {
  const AttachmentKeywordSessionTeardown();

  @override
  String get name => 'attachmentKeyword';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.close;

  @override
  Future<void> onTeardown() async => AttachmentKeywordConfigManager().clearCache();
}
