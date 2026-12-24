import 'package:core/utils/app_logger.dart';
import 'package:dio/dio.dart';

import '../../domain/entity/bridge_policy.dart';
import '../../domain/entity/drive_token_lease.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/usecase/exchange_drive_token_interactor.dart';
import '../../domain/usecase/workplace_call.dart';
import '../bridge/cozy_bridge.dart';
import 'drive_token_exchanger.dart';

export 'drive_token_exchanger.dart' show OidcRefreshTrigger;

/// Runs one Workplace call over bridge or bearer token, and owns the Drive
/// token (ADR-0125): the last exchanged one is kept in memory for one server
/// until Drive refuses it or the session ends.
class WorkplaceAccessModeRunner {
  WorkplaceAccessModeRunner({
    required ExchangeDriveTokenInteractor exchangeTokenInteractor,
    required String? Function() oidcTokenGetter,
    required OidcRefreshTrigger oidcRefreshTrigger,
    bool Function()? isBridgeAvailable,
  }) : _exchanger = DriveTokenExchanger(
          exchangeTokenInteractor: exchangeTokenInteractor,
          oidcTokenGetter: oidcTokenGetter,
          oidcRefreshTrigger: oidcRefreshTrigger,
        ),
        _oidcTokenGetter = oidcTokenGetter,
        _isBridgeAvailable = isBridgeAvailable ?? _cozyBridgeAvailable;

  final DriveTokenExchanger _exchanger;
  final String? Function() _oidcTokenGetter;
  final bool Function() _isBridgeAvailable;

  String? _server;
  String? _token;
  Future<String>? _exchange;

  /// Bumped on every session end.
  int _generation = 0;

  static bool _cozyBridgeAvailable() => CozyBridge.isSupported && CozyBridge.isAvailable;

  Future<T> run<T>(Uri platformUrl, WorkplaceCall<T> workplaceCall) async {
    // Read before the bridge: its fallback must not take the next session's token.
    final generation = _generation;
    if (_canUseBridge(workplaceCall)) {
      // No bearer replay unless opted in — the bridge may have already dispatched.
      if (workplaceCall.bridgePolicy != BridgePolicy.bearerReplay) {
        return workplaceCall(const BridgeAccessMode());
      }
      try {
        return await workplaceCall(const BridgeAccessMode());
      } catch (error) {
        logWarning(
          'WorkplaceAccessModeRunner::run: bridge failed, falling back to bearer token: $error',
          webConsoleEnabled: true,
        );
      }
    }
    return workplaceCall(await _bearerMode(platformUrl, generation));
  }

  /// Forgets the token and the running exchange; calls already started fail.
  void clearDriveToken() {
    _generation++;
    _server = null;
    _token = null;
    _exchange = null;
  }

  Future<BearerTokenAccessMode> _bearerMode(Uri platformUrl, int generation) async {
    final token = await _tokenFor(platformUrl, generation);
    return BearerTokenAccessMode(DriveTokenLease(
      token,
      generation: generation,
      ensureCurrent: _ensureCurrent,
      renewer: (refusedToken) => _renew(platformUrl, refusedToken, generation),
    ));
  }

  bool _canUseBridge(WorkplaceCall<Object?> workplaceCall) =>
      workplaceCall.bridgePolicy != BridgePolicy.never && _isBridgeAvailable();

  Future<String> _tokenFor(Uri platformUrl, int generation) async {
    _ensureCurrent(generation);
    // A call with no OIDC token must not choose the stored server.
    if (_token == null && _exchange == null && _oidcTokenGetter() == null) {
      throw WorkplaceTokenUnavailableException('OIDC token is unavailable');
    }
    _server ??= platformUrl.origin;
    if (platformUrl.origin != _server) return _exchangeFor(platformUrl, generation);
    return _token ?? await (_exchange ??= _exchangeAndStore(platformUrl, generation));
  }

  Future<String> _exchangeFor(Uri platformUrl, int generation) =>
      _exchanger.exchange(platformUrl, ensureCurrent: () => _ensureCurrent(generation));

  Future<String> _exchangeAndStore(Uri platformUrl, int generation) async {
    try {
      final token = await _exchangeFor(platformUrl, generation);
      _ensureCurrent(generation);
      return _token = token;
    } finally {
      // A cleared runner may already hold the next session's exchange.
      if (generation == _generation) _exchange = null;
    }
  }

  Future<String> _renew(Uri platformUrl, String refusedToken, int generation) async {
    _ensureCurrent(generation);
    if (platformUrl.origin == _server && _token == refusedToken) _token = null;
    if (platformUrl.origin != _server || (_token == null && _exchange == null)) {
      // Trace level: rides into Sentry as a breadcrumb, no event.
      logTrace(
        'WorkplaceAccessModeRunner::_renew: running a new exchange',
        webConsoleEnabled: true,
      );
    }
    try {
      return await _tokenFor(platformUrl, generation);
    } on DioException catch (error, stackTrace) {
      // A renewal runs inside the request's call: the exchange's own status
      // must not read as Drive's answer to that request.
      Error.throwWithStackTrace(
        WorkplaceTokenUnavailableException(
          'Drive access token exchange failed (${error.response?.statusCode ?? error.type.name})',
        ),
        stackTrace,
      );
    }
  }

  void _ensureCurrent(int generation) {
    if (generation != _generation) {
      throw WorkplaceTokenUnavailableException('The session ended');
    }
  }
}
