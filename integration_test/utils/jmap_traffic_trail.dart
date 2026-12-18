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
    final calls = _listOf(_mapOf(data)?['methodCalls']);
    if (calls == null) return 'non-JMAP';
    return calls.map(_describeRequestCall).toList().toString();
  }

  String _describeRequestCall(Object? call) {
    final args = _argsOf(call);
    final filter = args?['filter'];
    return '${_nameOf(call)}${filter == null ? '' : ' filter=${_short(jsonEncode(filter))}'}';
  }

  String _describeResponse(Response response) {
    final data = _mapOf(response.data);
    final accounts = _mapOf(data?['accounts']);
    if (accounts != null) {
      return 'SESSION status=${response.statusCode} accounts=${accounts.values.map(_nameOfAccount).toList()}';
    }
    final calls = _listOf(data?['methodResponses']);
    if (calls != null) {
      return 'RES status=${response.statusCode} ${calls.map(_describeCall).toList()}';
    }
    return 'RES ${response.requestOptions.method} ${response.requestOptions.path} status=${response.statusCode}';
  }

  String _describeCall(Object? call) {
    final args = _argsOf(call) ?? const {};
    if (_nameOf(call) == 'error') return 'error:${args['type']}';
    return [
      '${_nameOf(call)}(${args['accountId']})',
      ..._counts(args),
      ..._notUpdated(args),
      ..._emails(args),
    ].join(' ');
  }

  Iterable<String> _counts(Map args) sync* {
    for (final key in const ['ids', 'created', 'updated']) {
      final size = _sizeOf(args[key]);
      if (size != null) yield '$key=$size';
    }
  }

  Iterable<String> _notUpdated(Map args) {
    final failed = _mapOf(args['notUpdated']);
    return failed == null || failed.isEmpty ? const [] : ['notUpdated=${_short(jsonEncode(failed))}'];
  }

  /// The returned emails with their mailboxes and keywords, to tell which copy a list holds.
  Iterable<String> _emails(Map args) {
    final emails = _listOf(args['list']);
    return emails == null ? const [] : ['emails=${emails.map(_describeEmail).toList()}'];
  }

  String _describeEmail(Object? email) {
    final map = _mapOf(email);
    final mailboxes = _mapOf(map?['mailboxIds'])?.keys.join('+');
    final keywords = _mapOf(map?['keywords'])?.keys.join('+');
    return '${map?['id']}:in=$mailboxes:kw=$keywords';
  }

  Map? _mapOf(Object? value) => value is Map ? value : null;

  List? _listOf(Object? value) => value is List ? value : null;

  int? _sizeOf(Object? value) => value is Map ? value.length : (value is List ? value.length : null);

  String _nameOf(Object? call) => '${_listOf(call)?.firstOrNull}';

  Map? _argsOf(Object? call) {
    final parts = _listOf(call);
    return parts == null || parts.length < 2 ? null : _mapOf(parts[1]);
  }

  Object? _nameOfAccount(Object? account) => _mapOf(account)?['name'] ?? account;

  String _short(String text) => text.length <= 160 ? text : '${text.substring(0, 160)}…';
}
