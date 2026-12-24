import 'package:dio/dio.dart';

import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/entity/workplace_intent.dart';
import '../../domain/entity/workplace_intent_config.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/repository/workplace_repository.dart';
import '../../domain/usecase/create_drive_intent_call.dart';
import '../../domain/usecase/create_drive_intent_interactor.dart';

/// Creates a Drive intent.
class DriveIntentCreator {
  DriveIntentCreator(WorkplaceRepository repository)
      : _interactor = CreateDriveIntentInteractor(repository);

  final CreateDriveIntentInteractor _interactor;

  /// A `403` that reaches here survived the executor's one renewal, so it is
  /// [WorkplaceIntentForbiddenException]. Anything else is rethrown.
  Future<WorkplaceIntent> create(
    WorkplaceAccessMode accessMode,
    Uri platformUrl,
    WorkplaceIntentConfig config,
  ) async {
    try {
      return await CreateDriveIntentCall(_interactor, platformUrl, config)(accessMode);
    } on DioException catch (error, stackTrace) {
      if (error.response?.statusCode != 403) rethrow;
      Error.throwWithStackTrace(WorkplaceIntentForbiddenException(), stackTrace);
    }
  }
}
