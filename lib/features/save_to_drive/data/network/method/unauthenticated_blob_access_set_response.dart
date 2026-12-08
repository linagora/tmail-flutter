import 'package:jmap_dart_client/http/converter/account_id_converter.dart';
import 'package:jmap_dart_client/http/converter/id_converter.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/method/response/set_response.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/model/unauthenticated_blob_access.dart';

class UnauthenticatedBlobAccessSetResponse extends SetResponse<UnauthenticatedBlobAccess> {
  UnauthenticatedBlobAccessSetResponse(
    super.accountId, {
    super.created,
    super.notCreated,
  });

  static UnauthenticatedBlobAccessSetResponse deserialize(Map<String, dynamic> json) {
    return UnauthenticatedBlobAccessSetResponse(
      const AccountIdConverter().fromJson(json['accountId'] as String),
      created: (json['created'] as Map<String, dynamic>?)?.map((id, value) => MapEntry(
        const IdConverter().fromJson(id),
        UnauthenticatedBlobAccess.fromJson(value as Map<String, dynamic>),
      )),
      notCreated: (json['notCreated'] as Map<String, dynamic>?)?.map((id, value) => MapEntry(
        const IdConverter().fromJson(id),
        SetError.fromJson(value as Map<String, dynamic>),
      )),
    );
  }

  @override
  List<Object?> get props => [accountId, created, notCreated];
}
