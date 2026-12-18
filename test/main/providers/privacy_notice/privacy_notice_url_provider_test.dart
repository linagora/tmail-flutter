import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/privacy_notice_ecosystem_handler.dart';
import 'package:tmail_ui_user/main/providers/privacy_notice/privacy_notice_url_provider.dart';

import '../../../fixtures/capturing_log_handler.dart';

/// Exposes the [Ref] a provider is built with, like
/// `LinagoraEcosystemHandlerRegistry.ref` in production.
final _refProvider = Provider<Ref>((ref) => ref);

void main() {
  const envUrl = 'https://example.com/privacy';
  const ecosystemUrl = 'https://legal.example.org/ai';

  late ProviderContainer container;
  late PrivacyNoticeEcosystemHandler handler;
  late CapturingLogHandler logHandler;

  LinagoraEcosystem ecosystem(Object? url) => LinagoraEcosystem.deserialize(
    url == null ? {} : {'privacyNoticeUrl': url},
  );

  String? privacyNoticeUrl() => container.read(privacyNoticeUrlProvider);

  setUp(() {
    container = ProviderContainer();
    handler = PrivacyNoticeEcosystemHandler(ref: container.read(_refProvider));
    logHandler = CapturingLogHandler();
    AppLoggerRegistry.instance.registerHandler(logHandler);
  });

  tearDown(() {
    container.dispose();
    dotenv.clean();
    AppLoggerRegistry.instance.resetForTesting();
  });

  test('uses PRIVACY_NOTICE_URL before the ecosystem loads', () {
    dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': envUrl});

    expect(privacyNoticeUrl(), envUrl);
  });

  test('uses the ecosystem URL when env.file has none', () {
    dotenv.testLoad();

    handler.onEcosystemLoaded(ecosystem(ecosystemUrl));

    expect(privacyNoticeUrl(), ecosystemUrl);
  });

  test('prefers the ecosystem URL over PRIVACY_NOTICE_URL', () {
    dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': envUrl});

    handler.onEcosystemLoaded(ecosystem(ecosystemUrl));

    expect(privacyNoticeUrl(), ecosystemUrl);
  });

  test('falls back to PRIVACY_NOTICE_URL when the ecosystem has no URL', () {
    dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': envUrl});

    handler.onEcosystemLoaded(ecosystem(null));

    expect(privacyNoticeUrl(), envUrl);
    expect(logHandler.warningRecords, isEmpty);
  });

  for (final (description, value) in [
    ('not a string', 42),
    ('blank', '   '),
  ]) {
    test('warns and falls back when the ecosystem URL is $description', () {
      dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': envUrl});

      handler.onEcosystemLoaded(ecosystem(value));

      expect(privacyNoticeUrl(), envUrl);
      expect(logHandler.warningRecords, hasLength(1));
    });
  }

  test('SHOULD NOT link an ecosystem URL that is not http(s)', () {
    dotenv.testLoad();

    handler.onEcosystemLoaded(ecosystem('javascript:alert(1)'));

    expect(privacyNoticeUrl(), isNull);
  });

  test('drops the ecosystem URL when the ecosystem is cleared', () {
    dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': envUrl});
    handler.onEcosystemLoaded(ecosystem(ecosystemUrl));

    handler.onEcosystemCleared();

    expect(privacyNoticeUrl(), envUrl);
  });

  test('replaces the URL when another account loads a different ecosystem', () {
    dotenv.testLoad();
    handler.onEcosystemLoaded(ecosystem(ecosystemUrl));

    handler.onEcosystemLoaded(ecosystem('https://other.example.net/privacy'));

    expect(privacyNoticeUrl(), 'https://other.example.net/privacy');
  });
}
