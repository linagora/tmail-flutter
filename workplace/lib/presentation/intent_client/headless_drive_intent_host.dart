import 'dart:collection';
import 'dart:convert';

import 'package:core/utils/app_logger.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/exceptions/workplace_exceptions.dart';
import '../mixin/drive_intent_message_channel.dart';
import '../mixin/drive_intent_shims.dart';
import '../model/drive_origin_validator.dart';
import '../model/drive_web_view_guard.dart';
import 'drive_intent_host.dart';
import 'live_drive_web_views.dart';

/// Mobile host: a headless WebView whose message listener feeds the protocol.
/// Cookies persist between intents; logout closes it, then clears them.
class HeadlessDriveIntentHost implements DriveIntentHost {
  HeadlessDriveIntentHost();

  late final Future<void> Function() _closer = close;
  HeadlessInAppWebView? _webView;
  Future<void>? _running;
  Future<void>? _closing;
  DriveWebViewGuard? _guard;

  @override
  DriveOriginValidator get originValidator => const WebDriveOriginValidator();

  @override
  Future<void> open(
    Uri href, {
    required DriveIntentMessageCallback onMessage,
    required DriveIntentPageFailureCallback onPageLoadFailed,
    required DriveIntentRendererGoneCallback onRendererGone,
  }) async {
    _guard = DriveWebViewGuard(href);
    if (!_guard!.isAllowedIntentUrl) {
      throw DriveIntentPageLoadException('intent href rejected');
    }
    final webView = HeadlessInAppWebView(
      initialSettings: InAppWebViewSettings(
        useOnRenderProcessGone: true,
        useShouldOverrideUrlLoading: true,
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: DriveIntentShims.channelPostMessageShim,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ]),
      onWebViewCreated: (controller) => _attach(controller, href, onMessage, onPageLoadFailed),
      shouldOverrideUrlLoading: (_, action) async {
        if (action.isForMainFrame && !(_guard?.isOnIntentOrigin(action.request.url) ?? false)) {
          onPageLoadFailed(DriveIntentPageLoadException('navigation left the intent origin'));
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame == true) {
          onPageLoadFailed(DriveIntentPageLoadException('${error.type}'));
        }
      },
      onReceivedHttpError: (_, request, response) {
        if (request.isForMainFrame == true) {
          onPageLoadFailed(DriveIntentPageLoadException('HTTP ${response.statusCode}'));
        }
      },
      onRenderProcessGone: (_, __) => onRendererGone(),
      onWebContentProcessDidTerminate: (_) => onRendererGone(),
    );
    _webView = webView;
    LiveDriveWebViews.add(_closer);
    final running = webView.run();
    _running = running;
    await running;
  }

  Future<void> _attach(
    InAppWebViewController controller,
    Uri href,
    DriveIntentMessageCallback onMessage,
    DriveIntentPageFailureCallback onPageLoadFailed,
  ) async {
    try {
      await DriveIntentMessageChannel.attach(controller, (raw, origin) async {
        try {
          if (!(_guard?.isOnIntentOrigin(await controller.getUrl()) ?? false)) return;
        } catch (_) {
          return; // the WebView is being torn down
        }
        onMessage(raw, origin);
      });
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(href)));
    } catch (error) {
      log('HeadlessDriveIntentHost: attach failed: ${error.runtimeType}');
      onPageLoadFailed(
        error is DriveIntentPageLoadException ? error : DriveIntentPageLoadException('${error.runtimeType}'),
      );
    }
  }

  @override
  Future<void> postData(
    Map<String, dynamic> data, {
    required Uri href,
    String? client,
  }) async {
    if (!isValidDriveClient(client)) throw WorkplaceNoIntentClientException();
    final controller = _webView?.webViewController;
    if (controller == null) throw DriveIntentPageLoadException('WebView is not running');
    if (!(_guard?.isOnIntentOrigin(await controller.getUrl()) ?? false)) {
      throw DriveIntentPageLoadException('page left the intent origin');
    }
    await controller.evaluateJavascript(source: '''
      window.dispatchEvent(new MessageEvent('message', {
        data: ${jsonEncode(data)},
        origin: ${jsonEncode(client)},
        source: window
      }));
    ''');
  }

  @override
  Future<void> close() => _closing ??= _close().whenComplete(() => _closing = null);

  Future<void> _close() async {
    final webView = _webView;
    final running = _running;
    _webView = null;
    _running = null;
    try {
      // The plugin ignores dispose until run completes.
      await running;
    } catch (_) {
      // A failed start already surfaced through open().
    }
    try {
      await webView?.dispose();
    } catch (error) {
      log('HeadlessDriveIntentHost: dispose failed: ${error.runtimeType}');
    } finally {
      // Registered until disposed, so a logout mid-close waits for it.
      // A re-open during the close owns the registration now.
      if (_webView == null) LiveDriveWebViews.remove(_closer);
    }
  }
}
