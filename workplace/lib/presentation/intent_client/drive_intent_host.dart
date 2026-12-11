import '../model/drive_origin_validator.dart';

typedef DriveIntentPageFailureCallback = void Function(Object error);

typedef DriveIntentRendererGoneCallback = void Function();

/// Receives one raw message from the page with the origin the WebView reports.
typedef DriveIntentMessageCallback = void Function(String raw, String origin);

/// Where a background intent page lives: a hidden WebView. Messages from the
/// page reach [open]'s `onMessage`.
abstract class DriveIntentHost {
  DriveOriginValidator get originValidator;

  Future<void> open(
    Uri href, {
    required DriveIntentMessageCallback onMessage,
    required DriveIntentPageFailureCallback onPageLoadFailed,
    required DriveIntentRendererGoneCallback onRendererGone,
  });

  /// Delivers the intent data as the answer to the page's `ready`.
  Future<void> postData(
    Map<String, dynamic> data, {
    required Uri href,
    String? client,
  });

  /// Safe to call on every terminal path.
  Future<void> close();
}
