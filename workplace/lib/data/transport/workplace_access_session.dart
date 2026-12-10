import '../../domain/entity/workplace_access_mode.dart';

/// Re-resolves the access mode after Drive refused the current one.
typedef WorkplaceModeRenewer = Future<WorkplaceAccessMode> Function(
  WorkplaceAccessMode current,
);

/// The access mode one Workplace call runs under, plus the one way to swap a
/// stale bearer token for a fresh one in the middle of that call.
class WorkplaceAccessSession {
  WorkplaceAccessSession(this._mode, this._renewer);

  WorkplaceAccessMode _mode;
  final WorkplaceModeRenewer _renewer;

  WorkplaceAccessMode get mode => _mode;

  /// Throws [WorkplaceIntentForbiddenException] under the bridge, whose
  /// session cannot be renewed from here.
  Future<void> renew() async {
    _mode = await _renewer(_mode);
  }
}
