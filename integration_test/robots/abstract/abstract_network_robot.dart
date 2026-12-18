/// Mobile only: cuts and restores the device network. Null where the platform cannot toggle it.
abstract class AbstractNetworkRobot {
  /// Returns once the app itself reports the network as gone.
  Future<void> goOffline();

  /// Returns once the app itself reports the network as back.
  Future<void> goOnline();
}
