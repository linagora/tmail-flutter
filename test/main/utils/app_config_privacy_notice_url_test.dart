import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';

import '../../fixtures/capturing_log_handler.dart';

void main() {
  group('AppConfig.privacyNoticeUrl', () {
    void loadPrivacyNoticeUrl(String value) =>
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': value});

    late CapturingLogHandler logHandler;

    setUp(() {
      logHandler = CapturingLogHandler();
      AppLoggerRegistry.instance.registerHandler(logHandler);
    });

    tearDown(() {
      dotenv.clean();
      AppLoggerRegistry.instance.resetForTesting();
    });

    test('warns once for an invalid value read on every rebuild', () {
      loadPrivacyNoticeUrl('www.example.org/warn-once');

      for (var i = 0; i < 3; i++) {
        expect(AppConfig.privacyNoticeUrl, isNull);
      }
      expect(logHandler.warningRecords, hasLength(1));
    });

    test('warns once per invalid value when the value switches back', () {
      loadPrivacyNoticeUrl('www.example.org/first');
      expect(AppConfig.privacyNoticeUrl, isNull);
      loadPrivacyNoticeUrl('www.example.org/second');
      expect(AppConfig.privacyNoticeUrl, isNull);
      loadPrivacyNoticeUrl('www.example.org/first');
      expect(AppConfig.privacyNoticeUrl, isNull);

      expect(logHandler.warningRecords, hasLength(2));
    });

    test('checks the value again when it changes', () {
      loadPrivacyNoticeUrl('www.example.org/changed');
      expect(AppConfig.privacyNoticeUrl, isNull);

      loadPrivacyNoticeUrl('https://example.com/privacy');

      expect(AppConfig.privacyNoticeUrl, 'https://example.com/privacy');
      expect(logHandler.warningRecords, hasLength(1));
    });

    test('is null when the key is not set', () {
      dotenv.testLoad();

      expect(AppConfig.privacyNoticeUrl, isNull);
      expect(logHandler.warningRecords, isEmpty);
    });

    test('is null when the key is blank', () {
      loadPrivacyNoticeUrl('   ');

      expect(AppConfig.privacyNoticeUrl, isNull);
      expect(logHandler.warningRecords, isEmpty);
    });

    test('keeps an https URL', () {
      loadPrivacyNoticeUrl('https://example.com/privacy');

      expect(AppConfig.privacyNoticeUrl, 'https://example.com/privacy');
      expect(logHandler.warningRecords, isEmpty);
    });

    test('keeps an http URL, trimmed', () {
      loadPrivacyNoticeUrl('  http://example.com/privacy ');

      expect(AppConfig.privacyNoticeUrl, 'http://example.com/privacy');
    });

    test('keeps an upper case scheme', () {
      loadPrivacyNoticeUrl('HTTPS://example.com/privacy');

      expect(AppConfig.privacyNoticeUrl, 'HTTPS://example.com/privacy');
    });

    test('keeps the port, the path and the query unchanged', () {
      loadPrivacyNoticeUrl('https://legal.example.com:8443/en/ai/privacy?lang=en&v=2');

      expect(
        AppConfig.privacyNoticeUrl,
        'https://legal.example.com:8443/en/ai/privacy?lang=en&v=2',
      );
    });

    const rejectedUrls = [
      'javascript:alert(1)',
      'mailto:dpo@example.com',
      'ftp://example.com/privacy',
      'data:text/html,hello',
      '/privacy',
      'example.com/privacy',
      'https:///privacy',
      'https:%2f/example.com',
      'not a url',
    ];
    for (final url in rejectedUrls) {
      test('drops "$url", which is not an absolute http(s) URL', () {
        loadPrivacyNoticeUrl(url);

        expect(AppConfig.privacyNoticeUrl, isNull);
        expect(
          logHandler.warningRecords.map((record) => record.rawMessage),
          [
            'AppConfig::privacyNoticeUrl: PRIVACY_NOTICE_URL must be an absolute http(s) URL, no link is shown',
          ],
        );
      });
    }
  });
}
