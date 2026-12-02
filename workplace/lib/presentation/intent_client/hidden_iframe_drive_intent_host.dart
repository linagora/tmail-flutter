import 'package:core/presentation/views/html_viewer/iframe_message_source.dart';
import 'package:universal_html/html.dart' as html;

import '../model/drive_origin_validator.dart';
import '../router/drive_intent_message_router.dart';
import 'drive_intent_host.dart';

DriveIntentHost createBackgroundDriveIntentHost({
  required DriveIntentMessageRouter router,
}) =>
    HiddenIframeDriveIntentHost();

/// Web host: a 0x0 iframe. The router already listens on `window`, so this
/// only loads the page and posts to it. A failed load gives no signal; the
/// protocol timeouts cover it.
class HiddenIframeDriveIntentHost implements DriveIntentHost {
  html.IFrameElement? _iframe;

  @override
  DriveOriginValidator get originValidator => const WebDriveOriginValidator();

  @override
  Future<void> open(
    Uri href, {
    required DriveIntentPageFailureCallback onPageLoadFailed,
    required DriveIntentRendererGoneCallback onRendererGone,
  }) async {
    final iframe = html.IFrameElement()
      ..src = href.toString()
      ..tabIndex = -1
      ..setAttribute('aria-hidden', 'true')
      ..style.width = '0'
      ..style.height = '0'
      ..style.border = '0'
      ..style.position = 'absolute';
    _iframe = iframe;
    html.document.body?.append(iframe);
  }

  @override
  Future<void> postData(
    Map<String, dynamic> data, {
    required Uri href,
    String? client,
  }) async {
    _iframe?.contentWindow?.postMessage(data, href.origin);
  }

  @override
  bool ownsMessage(Object? source) =>
      source != null && isMessageFromIframe(source, _iframe);

  @override
  Future<void> close() async {
    _iframe?.remove();
    _iframe = null;
  }
}
