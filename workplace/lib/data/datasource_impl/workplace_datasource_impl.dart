import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:workplace/data/model/workplace_exchange_token_response.dart';
import '../model/workplace_exchange_token_request.dart';
import '../datasource/workplace_datasource.dart';
import '../model/workplace_enums.dart';
import '../model/workplace_intent_data_builder.dart';
import '../model/workplace_intent_request.dart';
import '../model/workplace_intent_response.dart';
import '../workplace_dio.dart';
import 'workplace_request_executor.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';

class WorkplaceDataSourceImpl implements WorkplaceDataSource {
  WorkplaceDataSourceImpl({WorkplaceRequestExecutor? executor})
      : _executor = executor ?? const WorkplaceRequestExecutor();

  static const _driveSlug = 'drive';

  final WorkplaceRequestExecutor _executor;

  Map<String, dynamic> _asJsonMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is String) return jsonDecode(data) as Map<String, dynamic>;
    throw FormatException(
      'Expected JSON object or string, got: ${data.runtimeType}',
    );
  }

  @override
  Future<WorkplaceIntent> createIntent({
    required Uri platformUrl,
    required WorkplaceAccessMode accessMode,
    required WorkplaceIntentConfig config,
  }) async {
    final data = await _executor.send(
      context: WorkplaceRequestContext(
        platformUrl: platformUrl,
        accessMode: accessMode,
      ),
      route: const WorkplaceRequestRoute(
        method: 'POST',
        pathSegments: ['intents'],
        forbiddenMeansStaleToken: true,
      ),
      body: WorkplaceRequestBody(dataFactory: () => _buildIntentRequest(config)),
    );
    return parseIntentResponse(data);
  }

  WorkplaceIntent parseIntentResponse(
    dynamic data, {
    bool requireHttps = kReleaseMode,
  }) {
    final parsed = WorkplaceIntentResponse.fromJson(_asJsonMap(data));
    final service = parsed.data.attributes.services
        .where((service) => service.slug == _driveSlug)
        .firstOrNull;
    if (service == null) {
      throw WorkplaceIntentUnsupportedException();
    }

    // The href carries session_code, so errors never include it.
    final intentUrl = Uri.tryParse(service.href);
    if (intentUrl == null) {
      throw ArgumentError('Intent URL is not a valid URL');
    }
    if (requireHttps && intentUrl.scheme != 'https') {
      throw ArgumentError('Intent URL must use HTTPS, got scheme: ${intentUrl.scheme}');
    }

    return WorkplaceIntent(
      intentId: parsed.data.id,
      intentUrl: intentUrl,
      client: parsed.data.attributes.client,
    );
  }

  Map<String, dynamic> _buildIntentRequest(WorkplaceIntentConfig config) =>
      WorkplaceIntentRequest(
        data: WorkplaceIntentDataRequest(
          type: WorkplaceDataRequestType.intents,
          attributes: WorkplaceIntentAttributesRequest(
            action: WorkplaceIntentDataBuilder.actionOf(config),
            type: WorkplaceDocType.files,
            permissions: [WorkplacePermission.get],
            data: WorkplaceIntentDataBuilder.dataOf(config),
          ),
        ),
      ).toJson();

  @override
  Future<String> exchangeToken(Uri platformUrl, String oidcIdToken) async {
    final response = await WorkplaceDio.instance.post(
      platformUrl.replace(
        pathSegments: [
          ...platformUrl.pathSegments.where((segment) => segment.isNotEmpty),
          'auth',
          'token_exchange',
        ],
      ).toString(),
      options: Options(
        headers: {'Accept': 'application/json'},
      ),
      data: WorkplaceExchangeTokenRequest(
        idToken: oidcIdToken,
        exchangeType: WorkplaceExchangeType.app,
      ).toJson(),
    );
    final data = WorkplaceExchangeTokenResponse.fromJson(_asJsonMap(response.data));
    final accessToken = data.accessToken;
    return accessToken;
  }
}
