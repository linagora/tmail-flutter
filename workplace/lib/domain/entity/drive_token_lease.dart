typedef DriveTokenRenewer = Future<String> Function(String refusedToken);

/// One call's hold on the Drive token, tied to the session it started in.
class DriveTokenLease {
  DriveTokenLease(
    this._token, {
    required this.generation,
    required this._ensureCurrent,
    required this._renewer,
  });

  String _token;
  final int generation;
  final void Function(int generation) _ensureCurrent;
  final DriveTokenRenewer _renewer;

  String get token => _token;

  /// Throws when the session that started this call has ended.
  void ensureCurrent() => _ensureCurrent(generation);

  /// The call's later requests send the token this stores.
  Future<void> renew(String refusedToken) async => _token = await _renewer(refusedToken);
}
