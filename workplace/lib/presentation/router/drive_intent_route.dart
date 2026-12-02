/// Receives one raw intent message already matched to its intent id.
typedef DriveIntentRawHandler = void Function(String raw, String? origin);

/// Decides whether a message origin may talk to this route.
typedef DriveIntentOriginCheck = bool Function(String? origin);

/// One intent's seat in the router: its id, the origins it accepts and where
/// its messages go.
class DriveIntentRoute {
  final String intentId;
  final DriveIntentOriginCheck acceptsOrigin;
  final DriveIntentRawHandler onMessage;

  const DriveIntentRoute({
    required this.intentId,
    required this.acceptsOrigin,
    required this.onMessage,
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
