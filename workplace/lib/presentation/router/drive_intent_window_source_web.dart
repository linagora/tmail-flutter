import 'dart:convert';

import 'package:universal_html/html.dart' as html;

import 'drive_intent_route.dart';
import 'drive_intent_window_source.dart';

DriveIntentWindowSource createPlatformDriveIntentWindowSource() =>
    _WebWindowSource();

/// Sole `message` listener for Drive intents on web. Guards for
/// [html.MessageEvent] and String/Map data before forwarding.
class _WebWindowSource implements DriveIntentWindowSource {
  void Function(html.Event)? _listener;

  @override
  void start(DriveIntentWindowHandler handler) {
    if (_listener != null) return;
    void listener(html.Event event) {
      if (event is! html.MessageEvent) return;
      dynamic data = event.data;
      if (data is Map) {
        data = jsonEncode(data);
      }
      if (data is! String) return;
      handler(data, event.origin, event);
    }

    _listener = listener;
    html.window.addEventListener('message', listener);
  }

  @override
  void stop() {
    final listener = _listener;
    if (listener == null) return;
    html.window.removeEventListener('message', listener);
    _listener = null;
  }
}
