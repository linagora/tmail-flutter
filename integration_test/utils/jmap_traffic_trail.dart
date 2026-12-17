import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Response;

/// Timestamped JMAP and session traffic of a test step, printed when the step fails.
class JmapTrafficTrail extends Interceptor {
  final _lines = <String>[];

  /// Runs [body] while recording the app's traffic; prints it under [tag] if [body] fails.
  static Future<T> record<T>(String tag, Future<T> Function() body) async {
    final trail = JmapTrafficTrail();
    final dio = Get.find<Dio>();
    dio.interceptors.add(trail);
    try {
      return await body();
    } catch (_) {
      trail._print(tag);
      rethrow;
    } finally {
      dio.interceptors.remove(trail);
    }
  }

  // debugPrint: app logs do not reach the CI console.
  void _print(String tag) {
    try {
      if (_lines.isEmpty) debugPrintSynchronously('[$tag TRAIL] no traffic recorded');
      for (final line in _lines) {
        debugPrintSynchronously('[$tag TRAIL] $line');
      }
    } catch (_) {
      // The diagnostic must never hide the test failure.
    }
  }

  void _add(String Function() describe) {
    String text;
    try {
      text = describe();
    } catch (e) {
      text = 'undecodable: $e';
    }
    _lines.add('${DateTime.now().toUtc().toIso8601String()} $text');
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _add(() => 'REQ ${_requestCalls(options.data)}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _add(() => _describeResponse(response));
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _add(() => 'ERROR ${err.requestOptions.method} ${err.requestOptions.path} '
        'status=${err.response?.statusCode} type=${err.type}');
    handler.next(err);
  }

  String _requestCalls(Object? data) {
    if (data is! Map || data['methodCalls'] is! List) return 'non-JMAP';
    return (data['methodCalls'] as List).map((call) {
      if (call is! List || call.length < 2 || call[1] is! Map) return 'unknown';
      final args = call[1] as Map;
      final filter = args['filter'] == null ? '' : ' filter=${_short(jsonEncode(args['filter']))}';
      return '${call[0]}$filter';
    }).toList().toString();
  }

  String _describeResponse(Response response) {
    final data = response.data;
    if (data is Map && data['accounts'] is Map) {
      final names = (data['accounts'] as Map).values.map((a) => a is Map ? a['name'] : a);
      return 'SESSION status=${response.statusCode} accounts=${names.toList()}';
    }
    if (data is Map && data['methodResponses'] is List) {
      final calls = (data['methodResponses'] as List).map(_describeCall).toList();
      return 'RES status=${response.statusCode} $calls';
    }
    return 'RES ${response.requestOptions.method} ${response.requestOptions.path} status=${response.statusCode}';
  }

  String _describeCall(Object? call) {
    if (call is! List || call.length < 2 || call[1] is! Map) return 'unknown';
    final args = call[1] as Map;
    if (call[0] == 'error') return 'error:${args['type']}';
    final parts = <String>[
      '${call[0]}(${args['accountId']})',
      if (args['ids'] is List) 'ids=${(args['ids'] as List).length}',
      if (args['created'] is Map) 'created=${(args['created'] as Map).length}',
      if (args['updated'] is Map) 'updated=${(args['updated'] as Map).length}',
      if (args['notUpdated'] is Map && (args['notUpdated'] as Map).isNotEmpty)
        'notUpdated=${_short(jsonEncode(args['notUpdated']))}',
    ];
    return parts.join(' ');
  }

  String _short(String text) => text.length <= 160 ? text : '${text.substring(0, 160)}…';
}
