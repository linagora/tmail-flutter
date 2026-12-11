import 'package:tmail_ui_user/features/base/session_end/session_end_handler.dart';
import 'package:workplace/presentation/utils/web_view_data_cleaner.dart';

/// Clears WebView cookies and storage, so the next account has no Drive session.
class WebViewSessionTeardown implements SessionTeardownHandler {
  const WebViewSessionTeardown();

  @override
  String get name => 'webView';

  @override
  SessionTeardownStage get stage => SessionTeardownStage.storage;

  @override
  Future<void> onTeardown() => clearAllWebViewData();
}
