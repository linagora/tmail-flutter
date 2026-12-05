import 'dart:convert';

import 'package:core/utils/app_logger.dart';
import 'package:flutter/foundation.dart';

import 'drive_intent_route.dart';
import 'drive_intent_window_source.dart';

/// The one place every Drive intent message goes through (ADR-0119): routes
/// by intent id so any number of intents can be open together.
class DriveIntentMessageRouter {
  DriveIntentMessageRouter({DriveIntentWindowSource? windowSource})
      : _windowSource = windowSource ?? createDriveIntentWindowSource();

  static DriveIntentMessageRouter instance = DriveIntentMessageRouter();

  static final _typePattern = RegExp(r'^intent-([^:]+):');

  final DriveIntentWindowSource _windowSource;
  final Map<String, DriveIntentRoute> _routes = {};

  /// Register before the intent's href loads so an early `ready` is not missed.
  DriveIntentRouteHandle register(DriveIntentRoute route) {
    if (_routes.containsKey(route.intentId)) {
      throw StateError('Drive intent already routed');
    }
    _routes[route.intentId] = route;
    if (_routes.length == 1) _windowSource.start(dispatch);
    return DriveIntentRouteHandle(() => _remove(route));
  }

  void _remove(DriveIntentRoute route) {
    if (!identical(_routes[route.intentId], route)) return;
    _routes.remove(route.intentId);
    if (_routes.isEmpty) _windowSource.stop();
  }

  void dispatch(String raw, String? origin, Object? source) {
    final id = intentIdOf(raw);
    if (id == null) return;
    final route = _routes[id];
    if (route == null) {
      log('DriveIntentMessageRouter: no route for intent $id');
      return;
    }
    if (!route.acceptsOrigin(origin)) {
      log('DriveIntentMessageRouter: dropped message from origin $origin');
      return;
    }
    if (!route.acceptsSource(source)) {
      log('DriveIntentMessageRouter: dropped message from another frame');
      return;
    }
    try {
      route.onMessage(raw, origin);
    } catch (error, stackTrace) {
      logError(
        'DriveIntentMessageRouter: route handler failed',
        exception: error,
        stackTrace: stackTrace,
      );
      _failRoute(route, error);
    }
  }

  void _failRoute(DriveIntentRoute route, Object error) {
    try {
      route.onError?.call(error);
    } catch (failure, stackTrace) {
      logError(
        'DriveIntentMessageRouter: route failure handler failed',
        exception: failure,
        stackTrace: stackTrace,
      );
    }
  }

  static String? intentIdOf(String raw) {
    try {
      final message = jsonDecode(raw);
      final type = message is Map ? message['type'] : null;
      return type is String ? _typePattern.firstMatch(type)?.group(1) : null;
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  int get routeCount => _routes.length;
}
