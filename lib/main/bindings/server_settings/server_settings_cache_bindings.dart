import 'package:get/get.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';

class ServerSettingsCacheBindings extends Bindings {
  @override
  void dependencies() {
    // Lives as long as serverSettingsCacheProvider, its only GetX access (ADR-0092).
    Get.put<ServerSettingsCache>(
      RiverpodServerSettingsCache(appProviderContainer),
      permanent: true,
    );
  }
}
