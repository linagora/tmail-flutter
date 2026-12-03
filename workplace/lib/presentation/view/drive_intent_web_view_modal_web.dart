import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/presentation/views/html_viewer/html_iframe_widget.dart';
import 'package:core/presentation/views/html_viewer/iframe_message_source.dart';
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:universal_html/html.dart' as html;
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/presentation/mixin/drive_intent_message_handler_mixin.dart';
import 'package:workplace/presentation/model/drive_intent_image_assets.dart';
import 'package:workplace/presentation/model/drive_intent_modal_dismiss.dart';
import 'package:workplace/presentation/model/drive_origin_validator.dart';
import 'package:workplace/presentation/view/drive_intent_skeleton_loader.dart';
import 'package:workplace/presentation/view/drive_intent_web_view_modal_shell.dart';

class DriveIntentWebViewModal extends StatefulWidget {
  final DriveIntentLoader intentLoader;
  /// Posted to the Drive page as the answer to its `ready`.
  final Map<String, dynamic> intentData;
  final DriveIntentImageAssets imageAssets;

  /// Card size on wide screens.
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
  html.IFrameElement? _iframeElement;

  @override
  DriveOriginValidator get originValidator => const WebDriveOriginValidator();

  @override
  bool ownsMessageSource(Object? source) =>
      source != null && isMessageFromIframe(source, _iframeElement);

  bool wideScreen(BuildContext context) {
    return ResponsiveUtils().isDesktop(context) ||
        ResponsiveUtils().isTabletLarge(context);
  }

  Widget _loadingWidget({
    required bool wideScreen,
    TMailButtonWidget? closeButton,
  }) {
    if (wideScreen) {
      return DriveIntentSkeletonLoader.table(
        imageAssets: widget.imageAssets,
        closeButton: closeButton,
      );
    }
    return DriveIntentSkeletonLoader.list(
      imageAssets: widget.imageAssets,
      closeButton: closeButton,
    );
  }

  @override
  void initState() {
    super.initState();
    startLoading(widget.intentLoader);
  }

  @override
  Future<void> loadIntent(WorkplaceIntent intent) async {
    // No web equivalent of mobile's onReceivedError: cross-origin iframes
    // expose no navigation-failure signal, and probing the URL first could
    // false-close on CSP mismatches — readyTimeout is the only safe fallback.
    _iframeElement!.src = intent.intentUrl.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isWideScreen = wideScreen(context);
    final shell = DriveIntentWebViewModalShell(
      insetPadding: isWideScreen
          ? const EdgeInsets.all(24)
          : EdgeInsets.zero,
      constraints: isWideScreen
          ? BoxConstraints(
              maxWidth: widget.wideSize.width,
              maxHeight: widget.wideSize.height,
            )
          : const BoxConstraints.expand(),
      shape: isWideScreen
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(6)),
            )
          : const RoundedRectangleBorder(),
      alignment: isWideScreen ? Alignment.center : null,
      closeIconPath: widget.imageAssets.closeIcon,
      onClose: cancel,
      onBarrierTap: () {
        if (widget.dismiss == DriveIntentModalDismiss.barrierOrBack &&
            !showSkeleton && !crossHidden) {
          cancel();
        }
      },
      loadingWidget: showSkeleton
          ? (closeButton) => _loadingWidget(
              wideScreen: isWideScreen,
              closeButton: closeButton,
            )
          : null,
      child: HtmlIframeWidget(
        key: const ValueKey('drive-intent-webview'),
        borderRadius: 6,
        onIframeCreated: (iframe) {
          final viewRecreated = _iframeElement != null &&
              !identical(_iframeElement, iframe);
          _iframeElement = iframe;
          notifyPlatformViewReady(viewRecreated: viewRecreated);
        },
      ),
    );
    // Keep the iframe ancestry stable across resize (#4738).
    return PopScope(
      canPop: !crossHidden,
      child: Stack(
        children: [
          Positioned.fill(
            child: PointerInterceptor(child: const SizedBox.expand()),
          ),
          SafeArea(
            top: !isWideScreen,
            left: false,
            right: false,
            bottom: false,
            child: shell,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> sendAck() async {
    // data: URIs have opaque 'null' origin — postMessage requires '*' for those.
    final targetOrigin = intentOrigin == 'null' ? '*' : intentOrigin;
    // dart:html's postMessage structured-clones the Map into a real JS
    // object, which is what Drive's intent page expects.
    _iframeElement?.contentWindow?.postMessage(widget.intentData, targetOrigin);
  }
}
