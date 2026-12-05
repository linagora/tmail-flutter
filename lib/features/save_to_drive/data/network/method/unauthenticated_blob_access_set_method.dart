import 'package:jmap_dart_client/http/converter/account_id_converter.dart';
import 'package:jmap_dart_client/http/converter/id_converter.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/method/method.dart';
import 'package:jmap_dart_client/jmap/core/method/request/set_method.dart';
import 'package:jmap_dart_client/jmap/core/request/request_invocation.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/model/unauthenticated_blob_access.dart';

class UnauthenticatedBlobAccessSetMethod extends MethodRequiringAccountId
    with OptionalCreate<UnauthenticatedBlobAccessCreation> {
  static final name = MethodName('UnauthenticatedBlobAccess/set');

  UnauthenticatedBlobAccessSetMethod(super.accountId);

  @override
  MethodName get methodName => name;

  @override
  Set<CapabilityIdentifier> get requiredCapabilities => {
    CapabilityIdentifier.jmapCore,
    SessionExtensions.linagoraUnauthenticatedBlobAccessCapability,
  };

  @override
  Map<String, dynamic> toJson() => {
    'accountId': const AccountIdConverter().toJson(accountId),
    if (create != null)
      'create': create!.map((id, item) =>
          MapEntry(const IdConverter().toJson(id), item.toJson())),
  };

  @override
  List<Object?> get props => [accountId, create];
}
