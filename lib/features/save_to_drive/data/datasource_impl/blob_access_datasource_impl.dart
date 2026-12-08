import 'package:dio/dio.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource/blob_access_datasource.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/unauthenticated_blob_access_api.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/exception_thrower.dart';

class BlobAccessDataSourceImpl implements BlobAccessDataSource {
  const BlobAccessDataSourceImpl(this._api, this._exceptionThrower);

  final UnauthenticatedBlobAccessApi _api;
  final ExceptionThrower _exceptionThrower;

  // Only HTTP failures reach the thrower; BlobAccess* errors are already final.
  @override
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) =>
      Future.sync(() => _api.mint(session, accountId, blobIds)).catchError(
        _exceptionThrower.throwException,
        test: (error) => error is DioException,
      );
}
