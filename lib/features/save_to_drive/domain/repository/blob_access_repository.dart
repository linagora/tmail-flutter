import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/blob_access_result.dart';

abstract class BlobAccessRepository {
  Future<Map<Id, BlobAccessResult>> mint(
    Session session,
    AccountId accountId,
    List<Id> blobIds,
  );
}
