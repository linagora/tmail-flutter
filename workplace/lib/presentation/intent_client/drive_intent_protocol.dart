import 'dart:async';

import 'package:core/utils/app_logger.dart';

import '../../domain/entity/workplace_intent.dart';
import '../../domain/message/workplace_intent_message.dart';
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
/// always leaves the host clean.
class DriveIntentProtocol {
  DriveIntentProtocol({
    this.readyTimeout = const Duration(seconds: 20),
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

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
  Timer? _timer;
  // Completes when host.open settles, so a close never overtakes the open.
  final Completer<void> _openSettled = Completer<void>();
  _Stage _stage = _Stage.loading;
  DateTime? _sentAt;
  void Function()? _detachCancel;

  WorkplaceIntent get _intent => _request.intent;

  DriveIntentResult _cut(DriveIntentCut cut) {
    final sentAt = _sentAt;
    return sentAt == null ? DriveIntentUnsent(cut) : DriveIntentUnanswered(cut, sentAt);
  }

  Future<DriveIntentResult> start() {
    // A stopped caller gets no page at all.
    if (_request.cancel.isCancelled) {
      return Future.value(const DriveIntentUnsent(DriveIntentCut.stopped));
    }
    _timer = Timer(
      _protocol.readyTimeout,
      () => _finish(_cut(DriveIntentCut.timeout)),
    );
    _detachCancel = _request.cancel.onCancel(() => _finish(_cut(DriveIntentCut.stopped)));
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
        onMessage: _onMessage,
        onPageLoadFailed: _onPageFailed,
        onRendererGone: () => _finish(_cut(DriveIntentCut.rendererGone)),
      );
    } catch (error) {
      _onPageFailed(error);
    } finally {
      _openSettled.complete();
    }
  }

  void _onPageFailed(Object error) {
    // Once the post started, Drive may hold the data: keep its post time.
    if (_sentAt == null) {
      _finish(DriveIntentPageFailed(error));
      return;
    }
    log('DriveIntentProtocol: page failed after the post: ${error.runtimeType}');
    _finish(_cut(DriveIntentCut.pageFailed));
  }

  void _onMessage(String raw, String origin) {
    if (_completer.isCompleted) return;
    if (!_acceptsOrigin(origin)) {
      log('DriveIntentProtocol: dropped a message from another origin');
      return;
    }
    _onRaw(raw);
  }

  void _onRaw(String raw) {
    final WorkplaceIntentMessage message;
    try {
      message = parseWorkplaceIntentMessage(_intent.intentId, raw);
    } catch (_) {
      log('DriveIntentProtocol: dropped a malformed message');
      return;
    }
    switch (message) {
      case WorkplaceIntentReadyMessage():
        _onReady();
      case WorkplaceIntentDoneMessage(:final document):
        _onDone(document);
      case WorkplaceIntentErrorMessage(:final message, :final status):
        _finish(DriveIntentErrored(message: message, status: status, sentAt: _sentAt));
      case WorkplaceIntentCancelMessage():
        _finish(DriveIntentCancelledByDrive(sentAt: _sentAt));
      default:
        break;
    }
  }

  void _onDone(Object? document) {
    final sentAt = _sentAt;
    // A done before the post cannot answer this data.
    if (sentAt == null) {
      log('DriveIntentProtocol: dropped a done before the data was posted');
      return;
    }
    _finish(DriveIntentDone(document, sentAt));
  }

  void _onReady() {
    if (_stage != _Stage.loading) return;
    _stage = _Stage.posting;
    // The ready deadline ends here; the result deadline also covers the post.
    _timer?.cancel();
    final timeout = _request.resultTimeout;
    _timer = timeout == null
        ? null
        : Timer(timeout, () => _finish(_cut(DriveIntentCut.timeout)));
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
      // The host does not promise a rejected post never reached Drive.
      log('DriveIntentProtocol: posting the data failed: ${error.runtimeType}');
      _finish(_cut(DriveIntentCut.pageFailed));
    }
  }

  void _finish(DriveIntentResult result) {
    if (_completer.isCompleted) return;
    _detachCancel?.call();
    _detachCancel = null;
    _timer?.cancel();
    unawaited(_closeHost());
    _completer.complete(result);
  }

  Future<void> _closeHost() async {
    // Closing before open settles could let the WebView appear after close.
    await _openSettled.future;
    try {
      await _request.host.close();
    } catch (error) {
      log('DriveIntentProtocol: closing the host failed: ${error.runtimeType}');
    }
  }
}

enum _Stage { loading, posting }
