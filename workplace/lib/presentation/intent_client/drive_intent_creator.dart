import 'package:core/utils/app_logger.dart';
import 'package:dio/dio.dart';

import '../../data/transport/workplace_access_session.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/repository/workplace_repository.dart';
import '../../domain/usecase/create_drive_intent_call.dart';
import '../../domain/usecase/create_drive_intent_interactor.dart';

/// Creates a Drive intent, renewing a refused bearer token once.
class DriveIntentCreator {
  DriveIntentCreator(WorkplaceRepository repository)
      : _interactor = CreateDriveIntentInteractor(repository);

  final CreateDriveIntentInteractor _interactor;

  /// A 403 means the token went stale: renew it and retry once, then give up
  /// with [WorkplaceIntentForbiddenException]. Anything else is rethrown.
  Future<WorkplaceIntent> create(
    WorkplaceAccessSession session,
    Uri platformUrl,
    WorkplaceIntentConfig config,
  ) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await CreateDriveIntentCall(_interactor, platformUrl, config)(session.mode);
      } on DioException catch (error, stackTrace) {
        if (error.response?.statusCode != 403) rethrow;
        if (attempt >= 1) {
          Error.throwWithStackTrace(WorkplaceIntentForbiddenException(), stackTrace);
        }
        // Trace level: rides into Sentry as a breadcrumb, no event.
        logTrace(
          'DriveIntentCreator::create: Drive refused the intent (403), renewing the token',
          webConsoleEnabled: true,
        );
        await session.renew();
      }
    }
  }
}
