import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/model/drive_web_view_guard.dart';

void main() {
  group('DriveWebViewGuard', () {
    final httpsGuard = DriveWebViewGuard(
      Uri.parse('https://drive.example.com/intent'),
      allowInsecure: false,
    );
    final httpUrl = Uri.parse('http://drive.example.com/intent');
    final dataUrl = Uri.parse('data:text/html,Drive');

    test('allows HTTPS navigation on the same origin', () {
      expect(httpsGuard.isAllowedIntentUrl, isTrue);
      expect(
        httpsGuard.isOnIntentOrigin(Uri.parse('https://drive.example.com/next')),
        isTrue,
      );
    });

    test('rejects a different host', () {
      expect(
        httpsGuard.isOnIntentOrigin(Uri.parse('https://other.example.com')),
        isFalse,
      );
    });

    test('rejects a different port', () {
      expect(
        httpsGuard.isOnIntentOrigin(Uri.parse('https://drive.example.com:8443')),
        isFalse,
      );
    });

    test('rejects a missing page URL', () {
      expect(httpsGuard.isOnIntentOrigin(null), isFalse);
    });

    test('rejects an HTTPS to HTTP scheme change', () {
      expect(httpsGuard.isOnIntentOrigin(httpUrl), isFalse);
    });

    test('allows HTTP intents and same-origin pages when enabled', () {
      final guard = DriveWebViewGuard(httpUrl, allowInsecure: true);

      expect(guard.isAllowedIntentUrl, isTrue);
      expect(
        guard.isOnIntentOrigin(Uri.parse('http://drive.example.com/next')),
        isTrue,
      );
    });

    test('rejects HTTP intents when insecure URLs are disabled', () {
      expect(
        DriveWebViewGuard(httpUrl, allowInsecure: false).isAllowedIntentUrl,
        isFalse,
      );
    });

    test('allows data intents and data pages when enabled', () {
      final guard = DriveWebViewGuard(dataUrl, allowInsecure: true);

      expect(guard.isAllowedIntentUrl, isTrue);
      expect(guard.isOnIntentOrigin(Uri.parse('data:text/html,Next')), isTrue);
      expect(guard.isOnIntentOrigin(Uri.parse('about:blank')), isTrue);
    });

    test('rejects data intents when insecure URLs are disabled', () {
      expect(
        DriveWebViewGuard(dataUrl, allowInsecure: false).isAllowedIntentUrl,
        isFalse,
      );
    });

    test('allowsNavigation checks only main-frame navigations', () {
      final other = Uri.parse('https://other.example.com');

      expect(
        httpsGuard.allowsNavigation(Uri.parse('https://drive.example.com/next'), isForMainFrame: true),
        isTrue,
      );
      expect(httpsGuard.allowsNavigation(other, isForMainFrame: true), isFalse);
      expect(httpsGuard.allowsNavigation(null, isForMainFrame: true), isFalse);
      expect(httpsGuard.allowsNavigation(other, isForMainFrame: false), isTrue);
    });
  });
}
