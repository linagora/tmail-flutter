import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';

/// Forgets the language the user picked.
class LanguageSessionTeardown implements SessionTeardownHandler {
  const LanguageSessionTeardown();

  @override
  String get name => 'language';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.storage;

  @override
  Future<void> onTeardown() => Get.find<LanguageCacheManager>().removeLanguage();
}
