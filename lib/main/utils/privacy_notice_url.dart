import 'package:core/utils/app_logger.dart';

/// [url] when it is an absolute http(s) URL, else null. A rejected value
/// logs a warning naming [source].
String? validPrivacyNoticeUrl(String? url, {required String source}) {
  if (url == null || url.isEmpty) return null;

  final uri = Uri.tryParse(url);
  final isAbsoluteHttpUrl = uri != null &&
      (uri.isScheme('http') || uri.isScheme('https')) &&
      uri.host.isNotEmpty;
  if (isAbsoluteHttpUrl) return url;

  logWarning(
    'validPrivacyNoticeUrl: $source must be an absolute http(s) URL, no link is shown',
    webConsoleEnabled: true,
  );
  return null;
}
