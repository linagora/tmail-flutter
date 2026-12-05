abstract final class DriveIntentShims {
  static const String channelName = 'driveIntentChannel';
  static const String handlerName = 'driveIntentMessage';

  // The shim forwards `targetOrigin` (the value the page chose to pass to
  // postMessage) as the second arg to the Flutter handler. This is intentional:
  // mobile WebViews have no browser-stamped origin, so we use targetOrigin as a
  // best-effort hint. On web, `event.origin` is browser-stamped and trustworthy;
  // on mobile the origin check is inherently weaker because the page controls
  // the targetOrigin value. Mitigation: we only open URLs from trusted sources.
  static String get parentPostMessageShim => '''
    window.parent = {
      postMessage: function(data, targetOrigin) {
        window.flutter_inappwebview.callHandler(
          '$handlerName',
          typeof data === 'string' ? data : JSON.stringify(data),
          targetOrigin
        );
      }
    };
    ''';

  // The listener stamps origin and frame, so targetOrigin is ignored.
  static String get channelPostMessageShim => '''
    window.parent = {
      postMessage: function(data) {
        $channelName.postMessage(typeof data === 'string' ? data : JSON.stringify(data));
      }
    };
    ''';

  // iOS zooms the page when a focused input has a font under 16px; capping the scale stops it.
  static const String noInputZoomShim = '''
    (function () {
      var meta = document.querySelector('meta[name=viewport]');
      if (!meta) {
        meta = document.createElement('meta');
        meta.name = 'viewport';
        document.head.appendChild(meta);
      }
      var content = meta.getAttribute('content') || 'width=device-width, initial-scale=1';
      if (!/maximum-scale/.test(content)) meta.setAttribute('content', content + ', maximum-scale=1');
    })();
    ''';
}
