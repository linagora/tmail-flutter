import 'package:flutter/foundation.dart';

/// Mobile WebView origin rules for Drive intent pages (ADR-0119).
class DriveWebViewGuard {
  // Mirrors parseIntentResponse: only release builds force https.
  const DriveWebViewGuard(this.intentUrl, {this.allowInsecure = !kReleaseMode});

  final Uri intentUrl;
  final bool allowInsecure;

  bool get isAllowedIntentUrl {
    if (intentUrl.scheme == 'https') return intentUrl.host.isNotEmpty;
    if (!allowInsecure) return false;
    return intentUrl.scheme == 'data' || (intentUrl.scheme == 'http' && intentUrl.host.isNotEmpty);
  }

  bool isOnIntentOrigin(Uri? url) {
    if (url == null || !isAllowedIntentUrl) return false;
    if (intentUrl.scheme == 'data') {
      return url.scheme == 'data' || url.toString() == 'about:blank';
    }
    return url.scheme == intentUrl.scheme && url.host == intentUrl.host && url.port == intentUrl.port;
  }

  bool allowsNavigation(Uri? url, {required bool isForMainFrame}) =>
      !isForMainFrame || isOnIntentOrigin(url);
}
