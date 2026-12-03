import 'dart:async';

import 'package:core/utils/app_logger.dart';

import '../../domain/entity/workplace_intent.dart';
import '../../domain/message/workplace_intent_message.dart';
import '../router/drive_intent_message_router.dart';
import '../router/drive_intent_route.dart';
import 'drive_intent_cancel_signal.dart';
import 'drive_intent_host.dart';
import 'drive_intent_result.dart';

/// Everything one intent run needs. [resultTimeout] null = wait for Drive
/// (MOVE has its own UI and no deadline).
class DriveIntentRunRequest {
  final WorkplaceIntent intent;
  final Map<String, dynamic> data;
  final DriveIntentHost host;
  final Duration? resultTimeout;
  final DriveIntentCancelSignal cancel;

  const DriveIntentRunRequest({
    required this.intent,
    required this.data,
    required this.host,
    required this.resultTimeout,
    required this.cancel,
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
  _Stage _stage = _Stage.loading;
  DateTime? _sentAt;

  WorkplaceIntent get _intent => _request.intent;

  DriveIntentResult _cut(DriveIntentCut cut) {
    final sentAt = _sentAt;
    return sentAt == null ? DriveIntentUnsent(cut) : DriveIntentUnanswered(cut, sentAt);
  }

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
      () => _finish(_cut(DriveIntentCut.timeout)),
    );
    unawaited(_request.cancel.whenCancelled.then(
      (_) => _finish(_cut(DriveIntentCut.stopped)),
    ));
    unawaited(_open());
    return _completer.future;
  }

  // A data: URI has no origin (Uri.origin throws); its page posts as 'null'.
  bool _acceptsOrigin(String? origin) => _request.host.originValidator.isValid(
        origin,
        intentOrigin: _intent.intentUrl.scheme == 'data' ? 'null' : _intent.intentUrl.origin,
        intentClient: null,
      );

  Future<void> _open() async {
    try {
      await _request.host.open(
        _intent.intentUrl,
        onPageLoadFailed: _onPageFailed,
        onRendererGone: () => _finish(_cut(DriveIntentCut.rendererGone)),
      );
    } catch (error) {
      _finish(DriveIntentPageFailed(error));
    }
  }

  void _onPageFailed(Object error) {
    // Once dispatched, only Drive's own answer or a timeout decides.
    if (_stage != _Stage.sent) _finish(DriveIntentPageFailed(error));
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
        _finish(DriveIntentDone(document, _sentAt ?? _protocol.now()));
      case WorkplaceIntentErrorMessage(:final message, :final status):
        _finish(DriveIntentErrored(message: message, status: status));
      case WorkplaceIntentCancelMessage():
        _finish(const DriveIntentCancelledByDrive());
      default:
        break;
    }
  }

  void _onReady() {
    if (_stage != _Stage.loading) return;
    _stage = _Stage.posting;
    unawaited(_postData());
  }

  Future<void> _postData() async {
    // Stamp at post start so a recovery LOOKUP can account for an in-flight post.
    _sentAt = _protocol.now();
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
    _stage = _Stage.sent;
    _timer?.cancel();
    final timeout = _request.resultTimeout;
    _timer = timeout == null
        ? null
        : Timer(timeout, () => _finish(_cut(DriveIntentCut.timeout)));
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

enum _Stage { loading, posting, sent }
