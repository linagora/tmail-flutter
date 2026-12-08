import 'package:flutter_test/flutter_test.dart';
import 'package:model/blob_access/unauthenticated_blob_access_capability.dart';
import 'package:tmail_ui_user/features/home/domain/converter/capability_properties_converter.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';

void main() {
  test('keeps blob access properties through session cache conversion', () {
    const json = {
      'endpoint': 'https://jmap.example.com/{accountId}/{blobId}?token={token}',
      'tokenTtlInSeconds': 300,
    };
    final deserialize = SessionExtensions.customMapCapabilitiesConverter[
        SessionExtensions.linagoraUnauthenticatedBlobAccessCapability]!;
    final serialized = CapabilityPropertiesConverter().toJson(deserialize(json));

    expect(serialized, json);
    final restored = deserialize(serialized!) as UnauthenticatedBlobAccessCapability;
    expect(restored.endpoint, json['endpoint']);
    expect(restored.tokenTtlInSeconds?.value, 300);
  });
}
