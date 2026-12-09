import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/exceptions/workplace_exceptions.dart';

import 'drive_intent_shims.dart';

typedef DriveIntentChannelCallback = void Function(String raw, String origin);

abstract final class DriveIntentMessageChannel {
  /// Throws [DriveIntentPageLoadException] when the WebView lacks the listener feature.
  static Future<void> attach(
    InAppWebViewController controller,
    DriveIntentChannelCallback onMainFrameMessage,
  ) async {
    if (defaultTargetPlatform == TargetPlatform.android &&
        !await WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
      throw DriveIntentPageLoadException('message listener unsupported');
    }
    await controller.addWebMessageListener(WebMessageListener(
      jsObjectName: DriveIntentShims.channelName,
      allowedOriginRules: {'*'},
      onPostMessage: (message, sourceOrigin, isMainFrame, _) {
        final raw = message?.data;
        if (!isMainFrame || raw is! String) return;
        // The plugin reports an opaque origin (a data: page) as null.
        onMainFrameMessage(raw, sourceOrigin == null ? 'null' : originOf(sourceOrigin.toString()));
      },
    ));
  }

  /// Strips a trailing `/` so it compares with `Uri.origin`.
  @visibleForTesting
  static String originOf(String source) =>
      source.endsWith('/') ? source.substring(0, source.length - 1) : source;
}
