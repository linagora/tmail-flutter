/// Where the Drive app and its files live for a given Workplace platform URL.
abstract final class DriveAppUrlResolver {
  /// Flat: `user.example.com` → `user-drive.example.com`; nested: → `drive.user.example.com`.
  static Uri driveAppUrl(Uri platformUrl, {required bool flatSubdomains}) {
    final host = platformUrl.host;
    final dot = host.indexOf('.');
    final driveHost = !flatSubdomains
        ? 'drive.$host'
        : dot <= 0 ? '$host-drive' : '${host.substring(0, dot)}-drive${host.substring(dot)}';
    return platformUrl.replace(host: driveHost, path: '', query: '');
  }

  /// Deep link that opens one file in the Drive app.
  static Uri fileUrl(Uri driveAppUrl, String fileId) => Uri(
        scheme: driveAppUrl.scheme,
        host: driveAppUrl.host,
        port: driveAppUrl.hasPort ? driveAppUrl.port : null,
        path: '/',
        fragment: '/file/${Uri.encodeComponent(fileId)}',
      );
}
