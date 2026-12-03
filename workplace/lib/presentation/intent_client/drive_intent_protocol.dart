import 'dart:async';

import 'package:core/utils/app_logger.dart';

import '../../domain/entity/workplace_intent.dart';
import '../../domain/message/workplace_intent_message.dart';
import '../router/drive_intent_message_router.dart';
import '../router/drive_intent_route.dart';
import 'drive_intent_cancel_signal.dart';
import 'drive_intent_host.dart';
import 'drive_intent_result.dart';

typedef DriveIntentDispatchedCallback = void Function(DateTime at);

/// Everything one intent run needs. [resultTimeout] null = wait for Drive
/// (MOVE has its own UI and no deadline).
class DriveIntentRunRequest {
  final WorkplaceIntent intent;
  final Map<String, dynamic> data;
  final DriveIntentHost host;
  final Duration? resultTimeout;
  final DriveIntentCancelSignal cancel;
  final DriveIntentDispatchedCallback? onDispatched;

  const DriveIntentRunRequest({
    required this.intent,
    required this.data,
    required this.host,
    required this.resultTimeout,
    required this.cancel,
    this.onDispatched,
  });
}

/// Drives one intent page through ready -> data -> done|error|cancel and
/// always leaves the router and the host clean.
class DriveIntentProtocol {
  DriveIntentProtocol({
    required this.router,
    this.readyTimeout = const Duration(seconds: 20),
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final DriveIntentMessageRouter router;
  final Duration readyTimeout;
  final DateTime Function() now;

  Future<DriveIntentResult> run(DriveIntentRunRequest request) =>
      _DriveIntentRun(this, request).start();
}

class _DriveIntentRun {
  _DriveIntentRun(this._protocol, this._request);

  final DriveIntentProtocol _protocol;
  final DriveIntentRunRequest _request;
  final Completer<DriveIntentResult> _completer = Completer<DriveIntentResult>();
  DriveIntentRouteHandle? _route;
  Timer? _timer;
  bool _ready = false;
  bool _dispatched = false;
  bool _posting = false;

  // The data may have reached Drive while postData is still in flight.
  bool get _maybeSent => _dispatched || _posting;

  WorkplaceIntent get _intent => _request.intent;

  Future<DriveIntentResult> start() {
    try {
      _route = _protocol.router.register(DriveIntentRoute(
        intentId: _intent.intentId,
        acceptsOrigin: _acceptsOrigin,
        acceptsSource: _request.host.ownsMessage,
        onMessage: _onRaw,
      ));
    } catch (error) {
      _finish(DriveIntentPageFailed(error));
      return _completer.future;
    }
    _timer = Timer(
      _protocol.readyTimeout,
      () => _finish(DriveIntentTimedOut(dispatched: _maybeSent)),
    );
    unawaited(_request.cancel.whenCancelled.then(
      (_) => _finish(DriveIntentAborted(dispatched: _maybeSent)),
    ));
    unawaited(_open());
    return _completer.future;
  }

  bool _acceptsOrigin(String? origin) => _request.host.originValidator.isValid(
        origin,
        intentOrigin: _intent.intentUrl.origin,
        intentClient: _intent.client,
      );

  Future<void> _open() async {
    try {
      await _request.host.open(
        _intent.intentUrl,
        onPageLoadFailed: _onPageFailed,
        onRendererGone: () => _finish(DriveIntentRendererGone(dispatched: _maybeSent)),
      );
    } catch (error) {
      _finish(DriveIntentPageFailed(error));
    }
  }

  void _onPageFailed(Object error) {
    // Once dispatched, only Drive's own answer or a timeout decides.
    if (!_dispatched) _finish(DriveIntentPageFailed(error));
  }

  void _onRaw(String raw, String? origin) {
    final WorkplaceIntentMessage message;
    try {
      message = parseWorkplaceIntentMessage(_intent.intentId, raw);
    } on FormatException {
      log('DriveIntentProtocol: dropped a malformed message');
      return;
    }
    switch (message) {
      case WorkplaceIntentReadyMessage():
        _onReady();
      case WorkplaceIntentDoneMessage(:final document):
        _finish(DriveIntentDone(document));
      case WorkplaceIntentErrorMessage(:final message, :final status):
        _finish(DriveIntentErrored(message: message, status: status));
      case WorkplaceIntentCancelMessage():
        _finish(const DriveIntentCancelledByDrive());
      default:
        break;
    }
  }

  void _onReady() {
    if (_ready) return;
    _ready = true;
    unawaited(_postData());
  }

  Future<void> _postData() async {
    _posting = true;
    // Stamped at post start: never later than the real send, so a recovery LOOKUP waits long enough.
    _request.onDispatched?.call(_protocol.now());
    try {
      await _request.host.postData(
        _request.data,
        href: _intent.intentUrl,
        client: _intent.client,
      );
    } catch (error) {
      _finish(DriveIntentPageFailed(error));
      return;
    }
    if (_completer.isCompleted) return;
    _dispatched = true;
    _timer?.cancel();
    final timeout = _request.resultTimeout;
    _timer = timeout == null
        ? null
        : Timer(timeout, () => _finish(const DriveIntentTimedOut(dispatched: true)));
  }

  void _finish(DriveIntentResult result) {
    if (_completer.isCompleted) return;
    _timer?.cancel();
    _route?.cancel();
    unawaited(_closeHost());
    _completer.complete(result);
  }

  Future<void> _closeHost() async {
    try {
      await _request.host.close();
    } catch (error) {
      log('DriveIntentProtocol: closing the host failed: ${error.runtimeType}');
    }
  }
}
