import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Wipes every cookie and all web storage of the app's WebViews, not only Drive's.
Future<void> clearAllWebViewData() async {
  if (PlatformInfo.isWeb) return;

  await _attempt('cookies', () => CookieManager.instance().deleteAllCookies());
  if (PlatformInfo.isAndroid) {
    await _attempt('storage', () => WebStorageManager.instance().deleteAllData());
  } else if (PlatformInfo.isIOS) {
    await _attempt(
      'storage',
      () => WebStorageManager.instance().removeDataModifiedSince(
        dataTypes: WebsiteDataType.ALL,
        date: DateTime.fromMillisecondsSinceEpoch(0),
      ),
    );
  }
}

/// Each step stands alone: a failed cookie wipe must not keep the storage wipe from running.
Future<void> _attempt(String step, Future<void> Function() action) async {
  try {
    await action();
  } catch (error) {
    log('clearAllWebViewData $step failed: ${error.runtimeType}');
  }
}
