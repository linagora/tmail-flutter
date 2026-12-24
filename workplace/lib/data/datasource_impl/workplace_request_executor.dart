import 'dart:convert';

import 'package:core/utils/app_logger.dart';
import 'package:dio/dio.dart';

import '../../domain/entity/drive_token_lease.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/entity/workplace_request_context.dart';
import '../bridge/cozy_bridge.dart';
import '../model/workplace_request_body.dart';
import '../model/workplace_request_route.dart';
import '../model/workplace_request_transfer.dart';
import '../workplace_dio.dart';

export '../../domain/entity/workplace_request_context.dart';
export '../model/workplace_request_body.dart';
export '../model/workplace_request_route.dart';
export '../model/workplace_request_transfer.dart';

typedef _Request = ({
  WorkplaceRequestRoute route,
  WorkplaceRequestBody body,
  WorkplaceRequestTransfer transfer,
});

/// cozy-stack's `400` errors for a token it no longer accepts.
const _staleTokenErrors = {'Expired token', 'Invalid JWT token'};

/// Sends one cozy-stack request over whichever access mode was resolved, and
/// renews a refused Drive token once (ADR-0125).
class WorkplaceRequestExecutor {
  const WorkplaceRequestExecutor();

  Future<dynamic> send({
    required WorkplaceRequestContext context,
    required WorkplaceRequestRoute route,
    WorkplaceRequestBody body = const WorkplaceRequestBody(),
    WorkplaceRequestTransfer transfer = const WorkplaceRequestTransfer(),
  }) async {
    return switch (context.accessMode) {
      // The bridge resolves once: no extra, no progress, no cancellation.
      BridgeAccessMode() => CozyBridge.fetchJson(
          method: route.method,
          path: _bridgePath(route),
          body: body.dataFactory?.call(),
          headers: body.headers.isEmpty ? null : body.headers,
        ),
      BearerTokenAccessMode(:final lease) => _sendWithLease(
          context.platformUrl, lease, (route: route, body: body, transfer: transfer)),
    };
  }

  String _bridgePath(WorkplaceRequestRoute route) {
    // Encode each segment so a literal '/' (e.g. a magic-folder id) becomes %2F.
    final path = '/${route.pathSegments.map(Uri.encodeComponent).join('/')}';
    if (route.queryParameters.isEmpty) return path;
    final query = route.queryParameters.entries
        .map((entry) =>
            '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}')
        .join('&');
    return '$path?$query';
  }

  Future<dynamic> _sendWithLease(
    Uri platformUrl,
    DriveTokenLease lease,
    _Request request,
  ) async {
    lease.ensureCurrent();
    final token = lease.token;
    try {
      return await _sendWithBearerToken(platformUrl, token, request);
    } on DioException catch (error) {
      if (!_isTokenRefusal(error.response, request.route)) rethrow;
      // Trace level: rides into Sentry as a breadcrumb, no event.
      logTrace(
        'WorkplaceRequestExecutor::send: Drive refused the token (${error.response?.statusCode})',
        webConsoleEnabled: true,
      );
      await lease.renew(token);
      lease.ensureCurrent();
      return _sendWithBearerToken(platformUrl, lease.token, request);
    }
  }

  bool _isTokenRefusal(Response<dynamic>? response, WorkplaceRequestRoute route) =>
      switch (response?.statusCode) {
        403 => route.forbiddenMeansStaleToken,
        400 => _staleTokenErrors.contains(_errorOf(response?.data)),
        _ => false,
      };

  Object? _errorOf(Object? data) {
    if (data is Map) return data['error'];
    if (data is! String) return null;
    try {
      final decoded = jsonDecode(data);
      return decoded is Map ? decoded['error'] : null;
    } on FormatException {
      return null;
    }
  }

  Future<dynamic> _sendWithBearerToken(
    Uri platformUrl,
    String accessToken,
    _Request request,
  ) async {
    final (:route, :body, :transfer) = request;
    // Fail fast instead of sending a malformed Authorization header.
    if (accessToken.trim().isEmpty) {
      throw StateError('Access token is empty');
    }
    final url = platformUrl.replace(
      pathSegments: [
        ...platformUrl.pathSegments.where((segment) => segment.isNotEmpty),
        ...route.pathSegments,
      ],
      queryParameters: {
        ...platformUrl.queryParameters,
        ...route.queryParameters,
        // Required for cozy-stack to accept a bearer-only (no session) request.
        'force_session_id': 'true',
      },
    ).toString();
    final response = await WorkplaceDio.instance.request(
      url,
      options: Options(
        method: route.method,
        headers: {
          'Authorization': 'Bearer $accessToken',
          // So a refusal carries its `error` field.
          'Accept': 'application/json',
          ...body.headers,
        },
        extra: body.extra,
        sendTimeout: transfer.timeout,
        receiveTimeout: transfer.timeout,
      ),
      data: body.dataFactory?.call(),
      onSendProgress: transfer.onSendProgress,
      cancelToken: transfer.cancelToken,
    );
    return response.data;
  }
}
