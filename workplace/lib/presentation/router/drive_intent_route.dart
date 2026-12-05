/// Receives one raw intent message already matched to its intent id.
typedef DriveIntentRawHandler = void Function(String raw, String? origin);

/// Receives one raw message with the origin and the sender (event or WebView).
typedef DriveIntentWindowHandler = void Function(
  String raw,
  String? origin,
  Object? source,
);

/// Decides whether a message origin may talk to this route.
typedef DriveIntentOriginCheck = bool Function(String? origin);

/// Decides whether a message was sent by this route's own frame.
typedef DriveIntentSourceCheck = bool Function(Object? source);

/// One intent's seat in the router: its id, the origins it accepts and where
/// its messages go.
class DriveIntentRoute {
  final String intentId;
  final DriveIntentOriginCheck acceptsOrigin;
  final DriveIntentSourceCheck acceptsSource;
  final DriveIntentRawHandler onMessage;

  /// Called when [onMessage] throws on a malformed message, so the intent can fail.
  final void Function(Object error)? onError;

  const DriveIntentRoute({
    required this.intentId,
    required this.acceptsOrigin,
    required this.acceptsSource,
    required this.onMessage,
    this.onError,
  });
}

/// Removes a route; safe to call on every terminal path.
class DriveIntentRouteHandle {
  final void Function() _remove;
  bool _cancelled = false;

  DriveIntentRouteHandle(this._remove);

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _remove();
  }
}
