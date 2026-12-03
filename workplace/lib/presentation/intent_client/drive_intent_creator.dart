import 'package:dio/dio.dart';

import '../../data/transport/workplace_access_session.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/repository/workplace_repository.dart';

/// Creates a Drive intent, renewing a refused bearer token once.
class DriveIntentCreator {
  DriveIntentCreator(this._repository);

  final WorkplaceRepository _repository;

  /// A 403 means the token went stale: renew it and retry once, then give up
  /// with [WorkplaceIntentForbiddenException]. Anything else is rethrown.
  Future<WorkplaceIntent> create(
    WorkplaceAccessSession session,
    Uri platformUrl,
    WorkplaceIntentConfig config,
  ) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await _repository.createIntent(
          platformUrl: platformUrl,
          accessMode: session.mode,
          config: config,
        );
      } on DioException catch (error) {
        if (error.response?.statusCode != 403) rethrow;
        if (attempt >= 1) throw WorkplaceIntentForbiddenException();
        await session.renew();
      }
    }
  }
}
