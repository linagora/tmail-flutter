
class UnauthenticatedBlobAccessCreation {
  const UnauthenticatedBlobAccessCreation();

  Map<String, dynamic> toJson() => {};
}

class UnauthenticatedBlobAccess {
  final String token;
  final DateTime? validUntil;

  const UnauthenticatedBlobAccess(this.token, this.validUntil);

  factory UnauthenticatedBlobAccess.fromJson(Map<String, dynamic> json) {
    final validUntil = json['validUntil'] as String?;
    return UnauthenticatedBlobAccess(
      json['token'] as String,
      validUntil == null ? null : DateTime.parse(validUntil),
    );
  }

  @override
  String toString() => 'UnauthenticatedBlobAccess([redacted])';
}
