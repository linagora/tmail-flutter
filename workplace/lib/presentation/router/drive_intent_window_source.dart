import 'drive_intent_route.dart';
import 'drive_intent_window_source_stub.dart'
    if (dart.library.html) 'drive_intent_window_source_web.dart';

/// Where raw intent messages enter the router: the browser `window` on web,
/// nothing on mobile (each WebView's JS channel calls the router directly).
abstract class DriveIntentWindowSource {
  void start(DriveIntentWindowHandler handler);

  void stop();
}

DriveIntentWindowSource createDriveIntentWindowSource() =>
    createPlatformDriveIntentWindowSource();
