import 'package:core/presentation/state/failure.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../domain/entity/bridge_policy.dart';
import '../../domain/entity/workplace_access_mode.dart';
import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/state/workplace_intent_state.dart';
import '../../domain/usecase/exchange_drive_token_interactor.dart';
import '../../domain/usecase/workplace_call.dart';
import '../../domain/usecase/workplace_closure_call.dart';
import '../bridge/cozy_bridge.dart';
import 'workplace_access_session.dart';

/// Triggers the host app's OIDC refresh; returns the refreshed id token.
typedef OidcRefreshTrigger = Future<String?> Function();

typedef WorkplaceSessionBody<T> = Future<T> Function(WorkplaceAccessSession session);

/// Runs one Workplace call over bridge or bearer token, resolved once per call:
/// one exchange, plus one retry after an OIDC refresh. [runSession] may renew a
/// refused bearer token once, so its body can run under two tokens.
class WorkplaceAccessModeRunner {
  WorkplaceAccessModeRunner({
    required this._exchangeTokenInteractor,
    required this._oidcTokenGetter,
    required this._oidcRefreshTrigger,
    bool Function()? isBridgeAvailable,
  }) : _isBridgeAvailable = isBridgeAvailable ?? _cozyBridgeAvailable;

  final ExchangeDriveTokenInteractor _exchangeTokenInteractor;
  final String? Function() _oidcTokenGetter;
  final OidcRefreshTrigger _oidcRefreshTrigger;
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
    final oidcToken = _oidcTokenGetter();
    if (oidcToken == null) throw WorkplaceTokenUnavailableException('OIDC token is unavailable');
    final accessToken = await _exchangeAccessToken(platformUrl, oidcToken);
    if (accessToken == null) throw WorkplaceTokenUnavailableException('Drive access token exchange failed');
    return BearerTokenAccessMode(accessToken);
  }

  bool _canUseBridge(WorkplaceCall<Object?> workplaceCall) =>
      workplaceCall.bridgePolicy != BridgePolicy.never && _isBridgeAvailable();

  Future<String?> _exchangeAccessToken(
    Uri platformUrl,
    String oidcToken, {
    bool refreshAttempted = false,
  }) async {
    final result = await _requestAccessToken(platformUrl, oidcToken);
    return result.fold(
      (failure) => _triggerRefreshOIDCToken(
        platformUrl: platformUrl,
        failedToken: oidcToken,
        failure: failure,
        refreshAttempted: refreshAttempted,
      ),
      (accessToken) => accessToken,
    );
  }

  Future<Either<Object, String?>> _requestAccessToken(
    Uri platformUrl,
    String oidcToken,
  ) async {
    String? accessToken;
    Object? caughtFailure;
    await for (final either in _exchangeTokenInteractor.execute(
      platformUrl,
      oidcToken,
    )) {
      either.fold(
        // reported by DriveIntentMessageHandlerMixin._failWith, the single funnel.
        (failure) => caughtFailure =
            failure is FeatureFailure ? failure.exception : WorkplaceExchangeTokenException(),
        (success) {
          if (success is ExchangeWorkplaceTokenSuccess) {
            accessToken = success.accessToken;
          }
        },
      );
    }
    return caughtFailure == null ? Right(accessToken) : Left(caughtFailure!);
  }

  /// Retries once on a stale-token response: reuses a concurrently refreshed
  /// token if one exists, else triggers a refresh.
  Future<String?> _triggerRefreshOIDCToken({
    required Uri platformUrl,
    required String failedToken,
    required Object failure,
    required bool refreshAttempted,
  }) async {
    if (refreshAttempted || !_isStaleSubjectToken(failure)) {
      throw failure;
    }

    // Mirrors AuthorizationInterceptors.validateToRetryTheRequestWithNewToken.
    final currentToken = _oidcTokenGetter();
    if (currentToken != null && currentToken != failedToken) {
      return _exchangeAccessToken(platformUrl, currentToken, refreshAttempted: true);
    }

    final refreshedToken = await _oidcRefreshTrigger();
    // Trace level: rides into Sentry as a breadcrumb on _failWith.
    logTrace(
      'WorkplaceAccessModeRunner::_triggerRefreshOIDCToken',
      extras: {
        'refreshReturnedToken': refreshedToken != null,
        'refreshReturnedSameToken': refreshedToken == failedToken,
      },
      webConsoleEnabled: true,
    );
    // IdP may omit id_token on refresh; retrying then would just re-401.
    if (refreshedToken == null || refreshedToken == failedToken) throw failure;

    return _exchangeAccessToken(platformUrl, refreshedToken, refreshAttempted: true);
  }

  // RFC 8693 invalid_grant is 400; token_exchange has also answered 401.
  bool _isStaleSubjectToken(Object failure) {
    if (failure is! DioException) return false;
    final statusCode = failure.response?.statusCode;
    return statusCode == 400 || statusCode == 401;
  }
}
