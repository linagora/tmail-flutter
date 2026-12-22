import 'package:core/utils/app_logger.dart';

import '../../domain/entity/bridge_policy.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/usecase/exchange_drive_token_interactor.dart';
import '../../domain/usecase/workplace_call.dart';
import '../../domain/usecase/workplace_closure_call.dart';
import '../bridge/cozy_bridge.dart';
import 'drive_token_exchanger.dart';
import 'workplace_access_session.dart';

export 'drive_token_exchanger.dart' show OidcRefreshTrigger;

typedef WorkplaceSessionBody<T> = Future<T> Function(WorkplaceAccessSession session);

/// Runs one Workplace call over bridge or bearer token, resolved once per call:
/// one exchange, plus one retry after an OIDC refresh. [runSession] may renew a
/// refused bearer token once, so its body can run under two tokens.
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
        _isBridgeAvailable = isBridgeAvailable ?? _cozyBridgeAvailable;

  final DriveTokenExchanger _exchanger;
  final bool Function() _isBridgeAvailable;

  static bool _cozyBridgeAvailable() => CozyBridge.isSupported && CozyBridge.isAvailable;

  Future<T> run<T>(Uri platformUrl, WorkplaceCall<T> workplaceCall) async {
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
    return workplaceCall(await _exchangeBearerMode(platformUrl));
  }

  /// Like [run], for a body that may need to renew a refused bearer token
  /// through its [WorkplaceAccessSession].
  ///
  /// A renewal re-resolves the mode mid-call, so the body can run under two
  /// bearer tokens and the call can cost two exchanges.
  Future<T> runSession<T>(
    Uri platformUrl,
    BridgePolicy bridgePolicy,
    WorkplaceSessionBody<T> body,
  ) => run(
        platformUrl,
        WorkplaceClosureCall<T>(
          bridgePolicy,
          (mode) => body(WorkplaceAccessSession(
            mode,
            (current) => _renewMode(platformUrl, current),
          )),
        ),
      );

  Future<WorkplaceAccessMode> _renewMode(
    Uri platformUrl,
    WorkplaceAccessMode current,
  ) async {
    if (current is! BearerTokenAccessMode) {
      throw WorkplaceIntentForbiddenException();
    }
    return _exchangeBearerMode(platformUrl);
  }

  Future<BearerTokenAccessMode> _exchangeBearerMode(Uri platformUrl) async {
    return BearerTokenAccessMode(await _exchanger.exchange(platformUrl));
  }

  bool _canUseBridge(WorkplaceCall<Object?> workplaceCall) =>
      workplaceCall.bridgePolicy != BridgePolicy.never && _isBridgeAvailable();
}
