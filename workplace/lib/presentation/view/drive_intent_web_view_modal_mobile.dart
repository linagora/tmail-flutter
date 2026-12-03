import 'dart:collection';
import 'dart:convert';

import '../mixin/drive_intent_message_channel.dart';
import '../mixin/drive_intent_message_handler_mixin.dart';
import '../mixin/drive_intent_shims.dart';
import '../model/drive_intent_image_assets.dart';
import '../model/drive_intent_modal_dismiss.dart';
import '../model/drive_origin_validator.dart';
import '../model/drive_web_view_guard.dart';
import '../router/drive_intent_message_router.dart';
import 'drive_intent_fake_page.dart';
import 'drive_intent_skeleton_loader.dart';
import 'drive_intent_web_view_modal_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';

class DriveIntentWebViewModal extends StatefulWidget {
  final DriveIntentLoader intentLoader;
  /// Posted to the Drive page as the answer to its `ready`.
  final Map<String, dynamic> intentData;
  final DriveIntentImageAssets imageAssets;

  /// Kept for parity with the web modal: mobile always fills the screen.
  final Size wideSize;

  final DriveIntentModalDismiss dismiss;

  const DriveIntentWebViewModal({
    super.key,
    required this.intentLoader,
    required this.intentData,
    required this.imageAssets,
    this.wideSize = const Size(800, 677),
    this.dismiss = DriveIntentModalDismiss.barrierOrBack,
  });

  @override
  State<DriveIntentWebViewModal> createState() =>
      _DriveIntentWebViewModalState();
}

class _DriveIntentWebViewModalState extends State<DriveIntentWebViewModal>
    with DriveIntentMessageHandlerMixin {
  InAppWebViewController? _webViewController;
  DriveWebViewGuard? _guard;

  @override
  DriveOriginValidator get originValidator => const DriveOriginValidator();

  @override
  bool ownsMessageSource(Object? source) => identical(source, this);

  @override
  void initState() {
    super.initState();
    startLoading(widget.intentLoader);
  }

  @override
  Future<void> loadIntent(WorkplaceIntent intent) async {
    _guard = DriveWebViewGuard(intent.intentUrl);
    if (!_guard!.isAllowedIntentUrl) {
      notifyPageLoadFailed(DriveIntentPageLoadException('intent href rejected'));
      return;
    }
    if (intent.intentUrl.scheme == 'data') {
      return _webViewController!.loadData(
        data: DriveIntentFakePage.buildHtml(intent.intentId),
      );
    }
    return _webViewController!.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(intent.intentUrl)),
    );
  }

  Future<void> _routeChannelMessage(String raw, String origin) async {
    try {
      if (!(_guard?.isOnIntentOrigin(await _webViewController?.getUrl()) ?? false)) return;
    } catch (_) {
      return; // the WebView is being torn down
    }
    DriveIntentMessageRouter.instance.dispatch(raw, origin, this);
  }

  // Only main-frame failures mean the page is unusable; subframe errors
  // (favicons, trackers) must not kill the picker. Unknown (null) counts as
  // subframe — worst case is falling back to the ready timeout.
  bool _isMainFrame(WebResourceRequest request) => request.isForMainFrame == true;

  void _handleLoadError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    if (!_isMainFrame(request)) return;
    notifyPageLoadFailed(
      DriveIntentPageLoadException('${error.type}: ${error.description}'),
    );
  }

  void _handleHttpError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceResponse errorResponse,
  ) {
    if (!_isMainFrame(request)) return;
    notifyPageLoadFailed(
      DriveIntentPageLoadException('HTTP ${errorResponse.statusCode}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !crossHidden,
      child: SafeArea(
        top: true,
        left: false,
        right: false,
        bottom: false,
        child: DriveIntentWebViewModalShell(
          insetPadding: EdgeInsets.zero,
          constraints: const BoxConstraints.expand(),
          shape: const RoundedRectangleBorder(),
          closeIconPath: widget.imageAssets.closeIcon,
          onClose: cancel,
          onBarrierTap: () {
            if (widget.dismiss == DriveIntentModalDismiss.barrierOrBack &&
                !showSkeleton && !crossHidden) {
              cancel();
            }
          },
          loadingWidget: showSkeleton
              ? (closeButton) => DriveIntentSkeletonLoader.list(
                  imageAssets: widget.imageAssets,
                  closeButton: closeButton,
                )
              : null,
          child: InAppWebView(
            key: const ValueKey('drive-intent-webview'),
            initialSettings: InAppWebViewSettings(
              useOnRenderProcessGone: true,
              useShouldOverrideUrlLoading: true,
            ),
            initialUserScripts: UnmodifiableListView([
              UserScript(
                source: DriveIntentShims.parentPostMessageShim,
                injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
              ),
            ]),
            onWebViewCreated: (controller) async {
              _webViewController = controller;
              try {
                await DriveIntentMessageChannel.attach(controller, _routeChannelMessage);
              } catch (error) {
                notifyPlatformViewFailed(
                  error is DriveIntentPageLoadException ? error : DriveIntentPageLoadException('$error'),
                );
                return;
              }
              notifyPlatformViewReady();
            },
            shouldOverrideUrlLoading: (_, action) async {
              if (action.isForMainFrame && !(_guard?.isOnIntentOrigin(action.request.url) ?? false)) {
                notifyLeftIntentOrigin();
                return NavigationActionPolicy.CANCEL;
              }
              return NavigationActionPolicy.ALLOW;
            },
            onReceivedError: _handleLoadError,
            onReceivedHttpError: _handleHttpError,
            onRenderProcessGone: (_, __) => notifyRendererGone(),
            onWebContentProcessDidTerminate: (_) => notifyRendererGone(),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> sendAck() async {
    if (!isValidDriveClient(intentClient)) {
      throw WorkplaceNoIntentClientException();
    }
    if (!(_guard?.isOnIntentOrigin(await _webViewController?.getUrl()) ?? false)) {
      throw DriveIntentPageLoadException('page left the intent origin');
    }
    // Embedded unquoted: JSON object syntax is valid JS object-literal syntax,
    // so `event.data` in the page ends up a real object, not a JSON string —
    // Drive's intent page never calls JSON.parse on it.
    final payload = jsonEncode(widget.intentData);
    await _webViewController?.evaluateJavascript(source: '''
      window.dispatchEvent(new MessageEvent('message', {
        data: $payload,
        origin: ${jsonEncode(intentClient)},
        source: window
      }));
    ''');
  }
}
