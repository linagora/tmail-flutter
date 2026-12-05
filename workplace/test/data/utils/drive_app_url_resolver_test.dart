import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/utils/drive_app_url_resolver.dart';

Uri _driveApp(String platformUrl, {required bool flat}) =>
    DriveAppUrlResolver.driveAppUrl(Uri.parse(platformUrl), flatSubdomains: flat);

void main() {
  group('DriveAppUrlResolver::driveAppUrl::', () {
    test('flat: puts -drive after the first label', () {
      expect(_driveApp('https://user.example.com', flat: true).host, 'user-drive.example.com');
    });

    test('flat single-label host: appends -drive', () {
      expect(_driveApp('https://localhost', flat: true).host, 'localhost-drive');
    });

    test('nested: prefixes drive.', () {
      expect(_driveApp('https://user.example.com', flat: false).host, 'drive.user.example.com');
    });

    test('keeps scheme and port, drops path and query', () {
      final url = _driveApp('https://user.example.com:8443/some/path?x=1', flat: true);

      expect((url.scheme, url.host, url.port), ('https', 'user-drive.example.com', 8443));
      expect(url.path, isEmpty);
      expect(url.queryParameters, isEmpty);
    });
  });

  group('DriveAppUrlResolver::fileUrl::', () {
    test('deep-links a file in the Drive app', () {
      final url = DriveAppUrlResolver.fileUrl(
        Uri.parse('https://user-drive.example.com'),
        'abc/d',
      );

      expect(url.toString(), 'https://user-drive.example.com/#/file/abc%2Fd');
    });

    test('keeps an explicit port', () {
      final url = DriveAppUrlResolver.fileUrl(Uri.parse('https://drive.local:8443'), 'id');

      expect(url.toString(), 'https://drive.local:8443/#/file/id');
    });
  });
}
