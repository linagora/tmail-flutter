/// A label created on the server for a seeded user, before the app mounts.
class ProvisioningServerLabel {
  final String user;
  final String keyword;
  final String displayName;
  final String? color;
  final bool readOnly;

  const ProvisioningServerLabel({
    required this.user,
    required this.keyword,
    required this.displayName,
    this.color,
    this.readOnly = false,
  });

  Map<String, Object> toJson() => {
        'user': user,
        'keyword': keyword,
        'displayName': displayName,
        if (color case final color?) 'color': color,
        if (readOnly) 'readOnly': true,
      };
}
