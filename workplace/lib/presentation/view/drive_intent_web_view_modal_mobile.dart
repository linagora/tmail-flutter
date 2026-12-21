import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import '../mixin/drive_intent_message_channel.dart';
import '../mixin/drive_intent_message_handler_mixin.dart';
import '../mixin/drive_intent_shims.dart';
import '../model/drive_intent_image_assets.dart';
import '../model/drive_intent_modal_dismiss.dart';
import '../model/drive_origin_validator.dart';
import '../model/drive_web_view_guard.dart';
import 'drive_intent_fake_page.dart';
import 'drive_intent_skeleton_loader.dart';
import 'drive_intent_web_view_modal_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/presentation/intent_client/live_drive_web_views.dart';

class DriveIntentWebViewModal extends StatefulWidget {
  final DriveIntentLoader intentLoader;
  final WorkplaceFilePickerConfigRequest? filePickerConfig;
  final Map<String, dynamic>? intentData;
  final DriveMoveResultParser? parseMoveResult;
  final DriveIntentModalDismiss dismiss;
  final Size wideSize;
  final DriveIntentImageAssets imageAssets;

  const DriveIntentWebViewModal({
    super.key,
    required this.intentLoader,
    required WorkplaceFilePickerConfigRequest this.filePickerConfig,
    required this.imageAssets,
    this.dismiss = DriveIntentModalDismiss.barrierOrBack,
    this.wideSize = const Size(800, 677),
  }) : intentData = null, parseMoveResult = null;

  const DriveIntentWebViewModal.move({
    super.key,
    required this.intentLoader,
    required Map<String, dynamic> this.intentData,
    required DriveMoveResultParser this.parseMoveResult,
    required this.imageAssets,
    this.dismiss = DriveIntentModalDismiss.barrierOrBack,
    this.wideSize = const Size(800, 677),
  }) : filePickerConfig = null;

  @override
  State<DriveIntentWebViewModal> createState() =>
      _DriveIntentWebViewModalState();
}

class _DriveIntentWebViewModalState extends State<DriveIntentWebViewModal>
    with DriveIntentMessageHandlerMixin {
  InAppWebViewController? _webViewController;
  DriveWebViewGuard? _guard;

  @override
  DriveMoveResultParser? get parseMoveResult => widget.parseMoveResult;

  bool get canDismiss => widget.dismiss == DriveIntentModalDismiss.barrierOrBack && !crossHidden;

  @override
  DriveOriginValidator get originValidator => isMove
      ? const WebDriveOriginValidator()
      : const MobileDriveOriginValidator();

  final _disposed = Completer<void>();

  // Logout waits for the visible MOVE teardown before it wipes Drive's cookies.
  Future<void> _closeForLogout() {
    if (mounted) cancel();
    return _disposed.future;
  }

  @override
  void initState() {
    super.initState();
    if (isMove) LiveDriveWebViews.add(_closeForLogout);
    startLoading(widget.intentLoader);
  }

  @override
  void dispose() {
    LiveDriveWebViews.remove(_closeForLogout);
    if (!_disposed.isCompleted) _disposed.complete();
    super.dispose();
  }

  @override
  Future<void> loadIntent(WorkplaceIntent intent) {
    _guard = DriveWebViewGuard(intent.intentUrl);
    if (isMove && !_guard!.isAllowedIntentUrl) {
      throw DriveIntentPageLoadException('intent href rejected');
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

  Future<void> _onWebViewCreated(InAppWebViewController controller) async {
    _webViewController = controller;
    try {
      if (isMove) {
        await DriveIntentMessageChannel.attach(controller, (raw, origin) async {
          if (await _isOnIntentOrigin()) onMessage(raw: raw, origin: origin);
        });
      } else {
        controller.addJavaScriptHandler(
          handlerName: DriveIntentShims.handlerName,
          callback: (args) => onMessage(
            raw: args[0] as String,
            origin: args.length > 1 ? args[1] as String? : null,
          ),
        );
      }
      if (mounted) notifyPlatformViewReady();
    } catch (error) {
      notifyPlatformViewFailed(DriveIntentPageLoadException('message listener failed: $error'));
    }
  }

  Future<bool> _isOnIntentOrigin() async {
    try {
      return _guard?.isOnIntentOrigin(await _webViewController?.getUrl()) ?? false;
    } catch (_) {
      return false;
    }
  }

  // Off-origin main-frame pages must never receive the picker config.
  Future<NavigationActionPolicy> _handleNavigation(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final guard = _guard;
    if (guard == null ||
        guard.allowsNavigation(
          action.request.url,
          isForMainFrame: action.isForMainFrame,
        )) {
      return NavigationActionPolicy.ALLOW;
    }
    notifyPageLoadFailed(
      DriveIntentPageLoadException('Navigation left the Drive origin'),
    );
    return NavigationActionPolicy.CANCEL;
  }

  @override
  Widget build(BuildContext context) {
    final webView = InAppWebView(
      key: const ValueKey('drive-intent-webview'),
      initialSettings: InAppWebViewSettings(
        useOnRenderProcessGone: true,
        useShouldOverrideUrlLoading: true,
        ignoresViewportScaleLimits: true,
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: isMove
              ? DriveIntentShims.channelPostMessageShim
              : DriveIntentShims.parentPostMessageShim,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
        // Only iOS zooms on input focus; the shim must not cost Android pinch zoom.
        if (defaultTargetPlatform == TargetPlatform.iOS)
          UserScript(
            source: DriveIntentShims.noInputZoomShim,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
          ),
      ]),
      onWebViewCreated: _onWebViewCreated,
      shouldOverrideUrlLoading: _handleNavigation,
      onReceivedError: _handleLoadError,
      onReceivedHttpError: _handleHttpError,
      onRenderProcessGone: (_, __) => _rendererGone(),
      onWebContentProcessDidTerminate: (_) => _rendererGone(),
    );
    return PopScope(
      canPop: canDismiss,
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
            if (!showSkeleton && canDismiss) cancel();
          },
          loadingWidget: showSkeleton
              ? (closeButton) => DriveIntentSkeletonLoader.list(
                  imageAssets: widget.imageAssets,
                  closeButton: crossHidden ? null : closeButton,
                )
              : null,
          child: webView,
        ),
      ),
    );
  }

  void _rendererGone() =>
      notifyPlatformViewFailed(DriveIntentPageLoadException('renderer terminated'));

  @override
  Future<void> sendAck() async {
    if (!isValidDriveClient(intentClient)) {
      throw WorkplaceNoIntentClientException();
    }
    if (!await _isOnIntentOrigin()) {
      throw DriveIntentPageLoadException('Page left the Drive origin');
    }
    // Embedded unquoted: JSON object syntax is valid JS object-literal syntax,
    // so `event.data` in the page ends up a real object, not a JSON string —
    // Drive's getFilePickerConfig never calls JSON.parse on it.
    final payload = jsonEncode(widget.intentData ?? widget.filePickerConfig!.toJson());
    await _webViewController?.evaluateJavascript(source: '''
      window.dispatchEvent(new MessageEvent('message', {
        data: $payload,
        origin: ${jsonEncode(intentClient)},
        source: window
      }));
    ''');
  }
}
