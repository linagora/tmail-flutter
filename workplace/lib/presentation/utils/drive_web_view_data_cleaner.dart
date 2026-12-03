import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

Future<void> clearDriveWebViewData() async {
  if (PlatformInfo.isWeb) return;

  try {
    await CookieManager.instance().deleteAllCookies();
    if (PlatformInfo.isAndroid) {
      await WebStorageManager.instance().deleteAllData();
    } else if (PlatformInfo.isIOS) {
      await WebStorageManager.instance().removeDataModifiedSince(
        dataTypes: WebsiteDataType.ALL,
        date: DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
  } catch (error) {
    log('clearDriveWebViewData failed: ${error.runtimeType}');
  }
}
