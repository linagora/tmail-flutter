import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/services.dart';

class IosBackgroundTask {
  const IosBackgroundTask();

  static const _channel = MethodChannel('twake.mail/background_task');
  static final _expirationCallbacks = <int, void Function()>{};
  static bool _handlerInstalled = false;

  /// Runs [body] with background time on iOS and calls [onExpire] if it expires.
  /// Runs [body] directly on other platforms or if the channel is unavailable.
  Future<T> run<T>(
    Future<T> Function() body, {
    required void Function() onExpire,
  }) async {
    if (!PlatformInfo.isIOS) return body();

    final id = await _begin();
    if (id == null) return body();

    _expirationCallbacks[id] = onExpire;
    try {
      return await body();
    } finally {
      _expirationCallbacks.remove(id);
      try {
        await _channel.invokeMethod<void>('end', {'id': id});
      } catch (error, stackTrace) {
        logError('Could not end the iOS background task',
          exception: error, stackTrace: stackTrace);
      }
    }
  }

  static Future<int?> _begin() async {
    try {
      if (!_handlerInstalled) {
        _channel.setMethodCallHandler(_handleMethodCall);
        _handlerInstalled = true;
      }
      final id = await _channel.invokeMethod<int>('begin', {'name': 'Drive upload'});
      if (id == null) logWarning('iOS did not grant background time');
      return id;
    } catch (error, stackTrace) {
      logError('Could not begin the iOS background task',
        exception: error, stackTrace: stackTrace);
      return null;
    }
  }

  static Future<void> _handleMethodCall(MethodCall call) async {
    final id = call.arguments;
    if (call.method == 'expired' && id is int) {
      _expirationCallbacks.remove(id)?.call();
    }
  }
}
