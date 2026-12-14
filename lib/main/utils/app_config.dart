import 'dart:io';

import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:tmail_ui_user/features/login/data/network/config/oidc_constant.dart';

class AppConfig {
  const AppConfig._();

  static const int defaultMinInputLengthAutocomplete = 3;
  static const int warningAttachmentFileSizeInMegabytes = 10;
  static const int defaultLimitAutocomplete = 8;

  static const String appDashboardConfigurationPath = "configurations/app_dashboard.json";
  static const String attachmentKeywordsConfigurationPath = "configurations/attachment_keywords.json";
  static const String iOSKeychainSharingGroupId = 'KUT463DS29.com.linagora.ios.teammail.shared';
  static const String iOSKeychainSharingService = 'com.linagora.ios.teammail.sessions';
  static const String saasPlatform = 'saas';
  static const String linagoraPrivacyUrl = 'https://github.com/linagora/tmail-flutter/blob/master/privacy.md';
  static const String saasRegistrationUrl = 'https://sign-up.twake.app';
  static const String saasJmapServerUrl = 'https://jmap.twake.app';

  static String get baseUrl => dotenv.get('SERVER_URL', fallback: '');
  static String get domainRedirectUrl => dotenv.get('DOMAIN_REDIRECT_URL', fallback: '');
  static String get webOidcClientId => dotenv.get('WEB_OIDC_CLIENT_ID', fallback: '');
  static bool get appGridDashboardAvailable {
    final supported = dotenv.get('APP_GRID_AVAILABLE', fallback: 'unsupported');
    if (supported == 'supported') {
      return true;
    }
    return false;
  }
  static bool get fcmAvailable {
    final supportedOtherPlatform = dotenv.get('FCM_AVAILABLE', fallback: 'unsupported');
    final supportedIOSPlatform = dotenv.get('IOS_FCM', fallback: 'unsupported');
    if (kIsWeb) return supportedOtherPlatform == 'supported';
    if (Platform.isIOS) {
      return supportedIOSPlatform == 'supported';
    } else {
      return supportedOtherPlatform == 'supported';
    }
  }
  static List<String> get oidcScopes {
    try {
      final envScopes = dotenv.get('OIDC_SCOPES', fallback: '');

      if (envScopes.isNotEmpty) {
        return envScopes.split(',');
      }

      return OIDCConstant.oidcScope;
    } catch (e) {
      return OIDCConstant.oidcScope;
    }
  }

  static String? get forwardWarningMessage {
    final forwardWarningMessage = dotenv.get(
      'FORWARD_WARNING_MESSAGE',
      fallback: '',
    );

    if (forwardWarningMessage.trim().isEmpty) {
      return null;
    }

    return forwardWarningMessage;
  }

  static String get _platformEnv => dotenv.get('PLATFORM', fallback: 'other');

  static bool get isSaasPlatForm => _platformEnv.toLowerCase() == saasPlatform;

  static bool get isWebSocketEchoPingEnabled => dotenv.get('WS_ECHO_PING', fallback: 'false') == 'true';

  static bool get isCozyIntegrationEnabled => dotenv.get('COZY_INTEGRATION', fallback: 'false') == 'true';

  static String get cozyExternalBridgeVersion => dotenv.get('COZY_EXTERNAL_BRIDGE_VERSION', fallback: '1.3.0');

  static bool get isForceEmailQueryEnabled =>
      dotenv.get('FORCE_EMAIL_QUERY', fallback: 'false') == 'true';

  /// The deployment's privacy notice (`PRIVACY_NOTICE_URL`), linked from the
  /// AI preferences. Null when unset or not an absolute http(s) URL.
  static String? get privacyNoticeUrl {
    final url = dotenv.get('PRIVACY_NOTICE_URL', fallback: '');
    // Read on every rebuild of the AI options: validate and warn once per value.
    if (url != _checkedPrivacyNoticeRaw) {
      _checkedPrivacyNoticeRaw = url;
      _checkedPrivacyNoticeUrl = _validatePrivacyNoticeUrl(url);
    }
    return _checkedPrivacyNoticeUrl;
  }

  static String? _checkedPrivacyNoticeRaw;
  static String? _checkedPrivacyNoticeUrl;
  static final Set<String> _warnedPrivacyNoticeUrls = {};

  static String? _validatePrivacyNoticeUrl(String url) {
    if (url.isEmpty) return null;

    final uri = Uri.tryParse(url);
    final isAbsoluteHttpUrl = uri != null &&
        (uri.isScheme('http') || uri.isScheme('https')) &&
        uri.host.isNotEmpty;
    if (isAbsoluteHttpUrl) return url;
    if (!_warnedPrivacyNoticeUrls.add(url)) return null;

    logWarning(
      'AppConfig::privacyNoticeUrl: PRIVACY_NOTICE_URL must be an absolute http(s) URL, no link is shown',
      webConsoleEnabled: true,
    );
    return null;
  }

  static final RegExp _languageRegionSeparator = RegExp('[-_]');

  /// Language codes from `ALLOWED_LANGUAGES` (e.g. `mn,en`), lowercased and
  /// without region (`pt-BR` → `pt`). Empty means every language is allowed.
  /// Web only: the mobile apps always offer every language.
  static List<String> get allowedLanguageCodes {
    if (!PlatformInfo.isWeb || !dotenv.isInitialized) return [];

    return dotenv
        .get('ALLOWED_LANGUAGES', fallback: '')
        .split(',')
        .map((code) => code.trim().toLowerCase().split(_languageRegionSeparator).first)
        .where((code) => code.isNotEmpty)
        .toList();
  }

  /// Hosts an openApp deep link may point the app to.
  static List<String> get deepLinkAllowedHosts => [
    Uri.parse(saasRegistrationUrl).host,
    Uri.parse(saasJmapServerUrl).host,
  ];
}