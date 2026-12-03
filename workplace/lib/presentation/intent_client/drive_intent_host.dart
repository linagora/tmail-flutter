import '../model/drive_origin_validator.dart';

typedef DriveIntentPageFailureCallback = void Function(Object error);

typedef DriveIntentRendererGoneCallback = void Function();

/// Where a background intent page lives: a hidden WebView on mobile, a hidden
/// iframe on web. Messages from the page reach the router, not the host.
abstract class DriveIntentHost {
  DriveOriginValidator get originValidator;

  Future<void> open(
    Uri href, {
    required DriveIntentPageFailureCallback onPageLoadFailed,
    required DriveIntentRendererGoneCallback onRendererGone,
  });

  /// Delivers the intent data as the answer to the page's `ready`.
  Future<void> postData(
    Map<String, dynamic> data, {
    required Uri href,
    String? client,
  });

  /// True when [source] is this host's own page.
  bool ownsMessage(Object? source);

  /// Safe to call on every terminal path.
  Future<void> close();
}
