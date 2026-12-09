import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';

/// Empties every cache of the account.
class CacheSessionTeardown implements SessionTeardownHandler {
  const CacheSessionTeardown();

  @override
  String get name => 'cache';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.storage;

  @override
  Future<void> onTeardown() => Get.find<CachingManager>().clearAll();
}

/// Closes Hive once every storage handler finished with it.
class HiveCloseSessionTeardown implements SessionTeardownHandler {
  const HiveCloseSessionTeardown();

  @override
  String get name => 'closeHive';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.close;

  @override
  Future<void> onTeardown() => Get.find<CachingManager>().closeHive();
}
