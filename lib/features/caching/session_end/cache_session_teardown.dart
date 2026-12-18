import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';

/// Empties every cache of the account. A box that could be neither cleared nor
/// deleted fails the handler, so the registry reports the data left on disk.
class CacheSessionTeardown implements SessionTeardownHandler {
  const CacheSessionTeardown();

  @override
  String get name => 'cache';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.storage;

  @override
  Future<void> onTeardown() => Get.find<CachingManager>().clearAllOrThrow();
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
