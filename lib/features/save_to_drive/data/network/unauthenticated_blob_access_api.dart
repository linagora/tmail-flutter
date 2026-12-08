import 'dart:async';
import 'dart:io' show HandshakeException, HttpException, SocketException;

import 'package:collection/collection.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dio/dio.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_properties.dart';
import 'package:jmap_dart_client/jmap/core/capability/core_capability.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/core/error/method/exception/error_method_response_exception.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/request/request_invocation.dart';
import 'package:jmap_dart_client/jmap/core/response/response_object.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/jmap_request.dart';
import 'package:model/blob_access/unauthenticated_blob_access_capability.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/model/unauthenticated_blob_access.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/method/unauthenticated_blob_access_set_method.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/method/unauthenticated_blob_access_set_response.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/exceptions/blob_access_exceptions.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/main/error/capability_validator.dart';
import 'package:uri/uri.dart';

typedef _BlobEndpoint = ({AccountId accountId, UriTemplate template});

class UnauthenticatedBlobAccessApi {
  final HttpClient _httpClient;
  final Duration _callTimeout;

  UnauthenticatedBlobAccessApi(
    this._httpClient, {
    this._callTimeout = const Duration(seconds: 15),
  });

  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) async {
    if (blobIds.isEmpty) return {};

    final endpoint = (accountId: accountId, template: _requireEndpoint(session, accountId));
    final core = session.getCapabilityProperties<CoreCapability>(
      accountId,
      CapabilityIdentifier.jmapCore,
    );
    final maxObjects = core?.maxObjectsInSet?.value.toInt() ??
        CapabilityIdentifierExtension.defaultMaxObjectsInSet;
    final maxCalls = core?.maxCallsInRequest?.value.toInt() ??
        CapabilityIdentifierExtension.defaultMaxCallsInRequest;
    if (maxObjects < 1 || maxCalls < 1) {
      throw const BlobAccessDenied(type: 'serverFail');
    }

    final results = <Id, BlobAccessResult>{};
    for (final batch in blobIds.toSet().slices(maxObjects).slices(maxCalls)) {
      results.addAll(await _mintBatch(endpoint, batch));
    }
    log('UnauthenticatedBlobAccessApi::mint: blob count = ${results.length}');
    return results;
  }

  UriTemplate _requireEndpoint(Session session, AccountId accountId) {
    final identifier = SessionExtensions.linagoraUnauthenticatedBlobAccessCapability;
    final accountCapability = session.accounts[accountId]?.accountCapabilities[identifier];
    if (accountCapability == null) throw const BlobAccessNotSupported();

    // An account can advertise support with an empty object. Its endpoint is then session-wide.
    final endpoint = _endpointOf(accountCapability) ?? _endpointOf(session.capabilities[identifier]);
    if (endpoint == null) throw const BlobAccessNotSupported();

    try {
      final template = UriTemplate(endpoint);
      if (_isDownloadTemplate(template)) return template;
    } on ParseException {
      throw const BlobAccessNotSupported();
    }
    throw const BlobAccessNotSupported();
  }

  String? _endpointOf(CapabilityProperties? capability) =>
      capability is UnauthenticatedBlobAccessCapability ? capability.endpoint : null;

  bool _isDownloadTemplate(UriTemplate template) {
    const example = {'accountId': 'account', 'blobId': 'blob', 'token': 'token'};
    if (_parseDownloadUri(template.expand(example)) == null) return false;

    final withoutVariables = template.expand({});
    return example.entries.every(
      (entry) => template.expand({entry.key: entry.value}) != withoutVariables,
    );
  }

  Future<Map<Id, BlobAccessResult>> _mintBatch(
    _BlobEndpoint endpoint,
    List<List<Id>> batch,
  ) async {
    final builder = JmapRequestBuilder(_httpClient, ProcessingInvocation());
    final requestedByCall = <MethodCallId, List<Id>>{};
    for (final chunk in batch) {
      final method = UnauthenticatedBlobAccessSetMethod(endpoint.accountId)
        ..addCreates({for (final id in chunk) id: const UnauthenticatedBlobAccessCreation()});
      builder.usings(method.requiredCapabilities);
      requestedByCall[builder.invocation(method).methodCallId] = chunk;
    }

    final response = await _execute(builder.build());
    return _collectResults(response, requestedByCall, endpoint);
  }

  Future<ResponseObject> _execute(JmapRequest request) async {
    final cancelToken = CancelToken();
    try {
      return await request.execute(cancelToken: cancelToken).timeout(_callTimeout);
    } on TimeoutException {
      // Abort the POST: a late mint would rotate the URL a retry already holds.
      cancelToken.cancel('blob access timeout');
      throw const BlobAccessTimeout();
    } on DioException catch (error) {
      // Only connectivity is a timeout; an HTTP failure keeps its type so the
      // shared exception handling (re-login on 401) can classify it.
      if (error.response == null && _isConnectivityFailure(error)) {
        throw const BlobAccessTimeout();
      }
      rethrow;
    } on SocketException {
      throw const BlobAccessTimeout();
    }
  }

  // Dio can wrap native connection failures with the unknown type.
  bool _isConnectivityFailure(DioException error) =>
      (error.type == DioExceptionType.unknown &&
          (error.error is SocketException ||
              error.error is HttpException ||
              error.error is HandshakeException)) ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.connectionError;

  Map<Id, BlobAccessResult> _collectResults(
    ResponseObject response,
    Map<MethodCallId, List<Id>> requestedByCall,
    _BlobEndpoint endpoint,
  ) {
    final results = <Id, BlobAccessResult>{};
    for (final entry in requestedByCall.entries) {
      final setResponse = _parseSetResponse(response, entry.key);
      for (final id in entry.value) {
        results[id] = _resultForBlob(setResponse, id, endpoint);
      }
    }
    return results;
  }

  UnauthenticatedBlobAccessSetResponse? _parseSetResponse(
    ResponseObject response,
    MethodCallId callId,
  ) {
    final name = UnauthenticatedBlobAccessSetMethod.name;
    final hasResponse = response.methodResponses.any((invocation) =>
        invocation.methodCallId == callId &&
        (invocation.methodName == name || invocation.methodName == ErrorMethodResponse.errorMethodName));
    if (!hasResponse) return null;

    try {
      return response.parse<UnauthenticatedBlobAccessSetResponse>(
        callId,
        UnauthenticatedBlobAccessSetResponse.deserialize,
        methodName: name,
      );
    } on TypeError {
      throw const BlobAccessDenied(type: 'serverFail');
    } on FormatException {
      throw const BlobAccessDenied(type: 'serverFail');
    } on ErrorMethodResponseException catch (error) {
      final methodError = error.errorResponse;
      if (methodError is UnknownMethodResponse) throw const BlobAccessNotSupported();
      if (methodError is ForbiddenMethodResponse) throw const BlobAccessDenied(type: 'forbidden');
      throw BlobAccessDenied(
        type: methodError is ErrorMethodResponse ? methodError.type.value : 'serverFail',
      );
    }
  }

  BlobAccessResult _resultForBlob(
    UnauthenticatedBlobAccessSetResponse? response,
    Id id,
    _BlobEndpoint endpoint,
  ) {
    final created = response?.created?[id];
    if (created == null) {
      final error = response?.notCreated?[id];
      return BlobAccessRefused(BlobAccessDenied(type: error?.type.value ?? 'serverFail'));
    }

    final url = _parseDownloadUri(endpoint.template.expand({
      'accountId': endpoint.accountId.id.value,
      'blobId': id.value,
      'token': created.token,
    }));
    if (url == null) return const BlobAccessRefused(BlobAccessDenied(type: 'serverFail'));
    return BlobAccessGranted(url, created.validUntil);
  }

  Uri? _parseDownloadUri(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.isAbsolute || !uri.hasAuthority || uri.host.isEmpty) return null;
    return uri.scheme == 'http' || uri.scheme == 'https' ? uri : null;
  }
}
