import 'package:flutter_test/flutter_test.dart';
import 'package:model/blob_access/unauthenticated_blob_access_capability.dart';

void main() {
  test('deserializes the advertised template and token lifetime', () {
    const endpoint = 'https://jmap.example.com/{accountId}/{blobId}?token={token}';
    final capability = UnauthenticatedBlobAccessCapability.deserialize({
      'endpoint': endpoint,
      'tokenTtlInSeconds': 300,
    });

    expect(capability.endpoint, endpoint);
    expect(capability.tokenTtlInSeconds?.value, 300);
    expect(capability.toString(), isNot(contains('token=')));
  });

  test('omits absent capability properties from JSON', () {
    final capability = UnauthenticatedBlobAccessCapability.deserialize({});

    expect(capability.endpoint, isNull);
    expect(capability.tokenTtlInSeconds, isNull);
    expect(capability.toJson(), isEmpty);
  });
}
