import 'package:jmap_dart_client/http/converter/unsigned_int_nullable_converter.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';

class UnauthenticatedBlobAccessCapability extends CapabilityProperties {
  final String? endpoint;
  final UnsignedInt? tokenTtlInSeconds;

  UnauthenticatedBlobAccessCapability({this.endpoint, this.tokenTtlInSeconds});

  static UnauthenticatedBlobAccessCapability deserialize(Map<String, dynamic> json) {
    return UnauthenticatedBlobAccessCapability(
      endpoint: json['endpoint'] as String?,
      tokenTtlInSeconds: const UnsignedIntNullableConverter()
          .fromJson((json['tokenTtlInSeconds'] as num?)?.toInt()),
    );
  }

  Map<String, dynamic> toJson() => {
    if (endpoint != null) 'endpoint': endpoint,
    if (tokenTtlInSeconds != null)
      'tokenTtlInSeconds':
          const UnsignedIntNullableConverter().toJson(tokenTtlInSeconds),
  };

  @override
  List<Object?> get props => [endpoint, tokenTtlInSeconds];

  @override
  String toString() => 'UnauthenticatedBlobAccessCapability([redacted])';
}
