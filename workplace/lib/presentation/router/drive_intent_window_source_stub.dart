import 'drive_intent_route.dart';
import 'drive_intent_window_source.dart';

DriveIntentWindowSource createPlatformDriveIntentWindowSource() =>
    _NoWindowSource();

class _NoWindowSource implements DriveIntentWindowSource {
  @override
  void start(DriveIntentWindowHandler handler) {}

  @override
  void stop() {}
}
