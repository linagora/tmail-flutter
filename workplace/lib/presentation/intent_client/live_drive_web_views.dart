import 'package:core/utils/app_logger.dart';

/// Logout closes live headless Drive WebViews before wiping cookies.
class LiveDriveWebViews {
  LiveDriveWebViews._();

  static final Set<Future<void> Function()> _closers = {};

  static void add(Future<void> Function() close) => _closers.add(close);

  static void remove(Future<void> Function() close) => _closers.remove(close);

  static Future<void> closeAll() async {
    final closers = List.of(_closers);
    _closers.clear();
    await Future.wait(closers.map((close) async {
      try {
        await close();
      } catch (error) {
        log('LiveDriveWebViews: close failed: ${error.runtimeType}');
      }
    }));
  }
}
