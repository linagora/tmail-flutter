import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/datasource/blob_access_datasource.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/repository/blob_access_repository.dart';

class BlobAccessRepositoryImpl implements BlobAccessRepository {
  const BlobAccessRepositoryImpl(this._dataSource);

  final BlobAccessDataSource _dataSource;

  @override
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  ) =>
      _dataSource.mint(session, accountId, blobIds);
}
