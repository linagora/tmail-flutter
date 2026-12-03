import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';
import 'package:workplace/domain/message/workplace_intent_message.dart';
import 'package:workplace/presentation/model/drive_intent_outcome.dart';
import 'package:workplace/presentation/model/drive_origin_validator.dart';
import 'package:workplace/presentation/router/drive_intent_message_router.dart';
import 'package:workplace/presentation/router/drive_intent_route.dart';

enum _Phase { waiting, loadingPage, interactive, closed }

/// Lazy so the modal starts the request only after its error handling is live.
typedef DriveIntentLoader = Future<WorkplaceIntent> Function();

/// Shared loading/messaging lifecycle for the mobile and web Drive intent modals.
mixin DriveIntentMessageHandlerMixin<T extends StatefulWidget> on State<T> {
  late String _intentId;
  String _intentOrigin = 'null';
  String? _intentClient;
  Timer? _readyTimeoutTimer;
  DriveIntentRouteHandle? _routeHandle;

  _Phase _phase = _Phase.waiting;
  WorkplaceIntent? _resolvedIntent;
  bool _platformViewReady = false;
  bool _crossHidden = false;

  /// Drive's own UI is on top of the modal (e.g. a nested folder dialog): Mail
  /// hides its close control and ignores barrier taps and back.
  bool get crossHidden => _crossHidden;

  bool get showSkeleton =>
      _phase == _Phase.waiting || _phase == _Phase.loadingPage;

  void _setPhase(_Phase next) {
    if (_phase == _Phase.closed || next == _phase) return;
    if (mounted) {
      setState(() => _phase = next);
    } else {
      _phase = next;
    }
  }

  String get intentOrigin => _intentOrigin;
  String? get intentClient => _intentClient;

  /// Covers silent failures like SSO blocking the page with no postMessage ever sent.
  Duration get readyTimeout => const Duration(seconds: 20);

  void startLoading(DriveIntentLoader intentLoader) {
    // Starts the deadline immediately so a platform view that never becomes
    // ready (e.g. WebView/iframe init silently failing) still times out.
    _restartReadyTimeout();
    unawaited(_loadIntent(intentLoader));
  }

  Future<void> _loadIntent(DriveIntentLoader intentLoader) async {
    try {
      final intent = await intentLoader();
      if (!mounted) return;
      _resolvedIntent = intent;
      _tryApplyIntent();
    } catch (e, s) {
      _failWith('intent loader failed', e, s);
    }
  }

  /// Single Sentry funnel for every failure path: reports the failing stage
  /// with the original exception and stack, then closes the modal.
  void _failWith(String stage, Object error, [StackTrace? stackTrace]) {
    logError(
      'driveIntent: $stage',
      exception: error,
      stackTrace: stackTrace,
    );
    _finish(DriveIntentOutcomeFailed(error));
  }

  void _restartReadyTimeout() {
    _readyTimeoutTimer?.cancel();
    _readyTimeoutTimer = Timer(readyTimeout, _handleReadyTimeout);
  }

  void notifyPlatformViewReady({bool viewRecreated = false}) {
    _platformViewReady = true;
    if (viewRecreated && _phase == _Phase.loadingPage) {
      final intent = _resolvedIntent;
      if (intent != null) {
        // A replacement iframe needs the resolved URL and a fresh deadline.
        _restartReadyTimeout();
        unawaited(_applyIntent(intent));
      }
      return;
    }
    _tryApplyIntent();
  }

  /// The intent can only be applied once: after both the intent resolved and
  /// the platform view reported ready, and before leaving [_Phase.waiting].
  bool get _canApplyIntent =>
      _resolvedIntent != null &&
      _platformViewReady &&
      _phase == _Phase.waiting;

  void _tryApplyIntent() {
    if (!_canApplyIntent) return;
    final intent = _resolvedIntent!;
    _intentId = intent.intentId;
    _intentOrigin = intent.intentUrl.scheme == 'data'
        ? 'null'
        : intent.intentUrl.origin;
    _intentClient = intent.client;
    // Before the href loads, so an early `ready` is not missed.
    if (!_registerRoute()) return;
    _setPhase(_Phase.loadingPage);
    unawaited(_applyIntent(intent));
  }

  bool _registerRoute() {
    try {
      _routeHandle = DriveIntentMessageRouter.instance.register(
        DriveIntentRoute(
          intentId: _intentId,
          acceptsOrigin: _isValidOrigin,
          acceptsSource: ownsMessageSource,
          onMessage: (raw, origin) => onMessage(raw: raw, origin: origin),
        ),
      );
      return true;
    } catch (e, s) {
      _failWith('registering the intent route failed', e, s);
      return false;
    }
  }

  Future<void> _applyIntent(WorkplaceIntent intent) async {
    try {
      await loadIntent(intent);
    } catch (e, s) {
      _failWith('loading intent into platform view failed', e, s);
    }
  }

  /// Async so platform-channel failures (e.g. WebView loadUrl) reject the
  /// returned future and are funneled instead of becoming uncaught errors.
  Future<void> loadIntent(WorkplaceIntent intent);

  /// Fails fast on a main-frame page load failure instead of waiting for
  /// [readyTimeout]. Only honored while the Drive page is loading: earlier
  /// errors cannot be ours, later ones belong to the page's error protocol.
  void notifyPageLoadFailed(Object error) {
    if (_phase != _Phase.loadingPage) {
      log('driveIntent: ignored page load failure in phase $_phase: $error');
      return;
    }
    _failWith('platform view failed to load page', error);
  }

  /// The platform view could not be set up (e.g. no message listener): fails in any phase.
  void notifyPlatformViewFailed(Object error) {
    _failWith('platform view setup failed', error);
  }

  /// The page left the intent origin: it can no longer finish the intent, in any phase.
  void notifyLeftIntentOrigin() {
    _failWith(
      'navigation left the intent origin',
      DriveIntentPageLoadException('navigation left the intent origin'),
    );
  }

  /// The page's renderer died: no further message can come, in any phase.
  void notifyRendererGone() {
    _failWith(
      'web view renderer terminated',
      DriveIntentPageLoadException('renderer terminated'),
    );
  }

  void _handleReadyTimeout() {
    _failWith(
      'timed out waiting for ready after $readyTimeout',
      DriveIntentTimeoutException(),
    );
  }

  /// Protocol messages only make sense while the Drive page is loaded:
  /// before that [_intentId]/[_intentOrigin] are unset, after close the
  /// outcome is already delivered.
  bool get _acceptsMessages =>
      _phase == _Phase.loadingPage || _phase == _Phase.interactive;

  void onMessage({required String raw, required String? origin}) {
    if (!_acceptsMessages) return;
    if (!_isValidOrigin(origin)) {
      log('driveIntent: dropped message from unexpected origin: $origin');
      return;
    }
    final WorkplaceIntentMessage msg;
    try {
      msg = WorkplaceIntentMessage.parse(_intentId, raw);
    } catch (e, s) {
      // The router only delivers messages of this intent: a malformed one
      // means the Drive page broke the protocol.
      _failWith('malformed message for the intent', e, s);
      return;
    }
    unawaited(_dispatchWorkplaceMessage(msg));
  }

  Future<void> _dispatchWorkplaceMessage(WorkplaceIntentMessage msg) async {
    try {
      await _handleWorkplaceMessage(msg);
    } catch (e, s) {
      _failWith('handling workplace message failed', e, s);
    }
  }

  bool _isValidOrigin(String? origin) => originValidator.isValid(
        origin,
        intentOrigin: _intentOrigin,
      );

  /// Origin rule for the messages of this host.
  @protected
  DriveOriginValidator get originValidator;

  /// True when [source] is this modal's own frame (web iframe window, mobile WebView).
  @protected
  bool ownsMessageSource(Object? source);

  Future<void> _handleWorkplaceMessage(WorkplaceIntentMessage msg) async {
    switch (msg) {
      case WorkplaceIntentReadyMessage():
        log('driveIntent: ready received, sending ack');
        await sendAck();
        break;
      case WorkplaceIntentDoneMessage():
        log('driveIntent: done received');
        _finish(DriveIntentOutcomeDone(msg.document));
        break;
      case WorkplaceIntentErrorMessage():
        _failWith(
          'drive page reported error',
          DriveIntentErrorException(message: msg.message, status: msg.status),
        );
        break;
      case WorkplaceIntentCancelMessage():
        log('driveIntent: cancel received, closing modal');
        _finish(const DriveIntentOutcomeCancelled());
        break;
      default:
        _handleUiMessage(msg);
    }
  }

  /// Messages that change what the modal shows without ending the intent.
  void _handleUiMessage(WorkplaceIntentMessage msg) {
    switch (msg) {
      case WorkplaceIntentReadyToUseMessage():
        log('driveIntent: readyToUse received, hiding loading');
        _readyTimeoutTimer?.cancel();
        _setPhase(_Phase.interactive);
        break;
      case WorkplaceIntentHideCrossMessage():
        _setCrossHidden(true);
        break;
      case WorkplaceIntentShowCrossMessage():
        _setCrossHidden(false);
        break;
      case WorkplaceIntentUnknownMessage():
        log('driveIntent: unknown message type ${msg.type}, discarded');
        break;
      default:
        break;
    }
  }

  void _setCrossHidden(bool hidden) {
    if (_phase == _Phase.closed || hidden == _crossHidden) return;
    if (mounted) {
      setState(() => _crossHidden = hidden);
    } else {
      _crossHidden = hidden;
    }
  }

  void cancel() => _finish(const DriveIntentOutcomeCancelled());

  @override
  void dispose() {
    _readyTimeoutTimer?.cancel();
    _routeHandle?.cancel();
    super.dispose();
  }

  void _finish(DriveIntentOutcome outcome) {
    if (_phase == _Phase.closed) return;
    _setPhase(_Phase.closed);
    _readyTimeoutTimer?.cancel();
    _routeHandle?.cancel();
    // Once closed, the timeout is cancelled and _finish won't run again, so
    // the pop must happen even if a subclass hook throws — otherwise the
    // modal hangs with no fallback. Each hook is guarded independently so a
    // throwing onCleanup still runs onFinished, and neither escapes into the
    // unawaited futures that call _finish as an unobserved async error.
    try {
      onCleanup();
    } catch (e, s) {
      logError('driveIntent: onCleanup failed', exception: e, stackTrace: s);
    }
    try {
      onFinished(outcome);
    } catch (e, s) {
      logError('driveIntent: onFinished failed', exception: e, stackTrace: s);
    }
    // Guarded like the hooks above: _finish runs from Timer/unawaited paths, so
    // a throwing pop must not escape as an uncaught async error.
    try {
      if (mounted) _popOwnRoute(outcome);
    } catch (e, s) {
      logError('driveIntent: pop failed', exception: e, stackTrace: s);
    }
  }

  /// Closes this dialog's own route: with another Drive dialog on top, a plain
  /// pop would hand the outcome to the wrong one.
  void _popOwnRoute(DriveIntentOutcome outcome) {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      navigator.pop(outcome);
    } else {
      navigator.removeRoute(route, outcome);
    }
  }

  /// Async so ack-delivery failures (e.g. evaluateJavascript) reject the
  /// returned future and are funneled instead of becoming uncaught errors.
  Future<void> sendAck();

  void onCleanup() {}

  @protected
  void onFinished(DriveIntentOutcome outcome) {}

  @visibleForTesting
  void cancelReadyTimeoutForTesting() => _readyTimeoutTimer?.cancel();
}
