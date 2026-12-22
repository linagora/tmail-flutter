import 'package:core/presentation/state/failure.dart';
import 'package:core/utils/app_logger.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../domain/exceptions/workplace_exceptions.dart';
import '../../domain/state/workplace_intent_state.dart';
import '../../domain/usecase/exchange_drive_token_interactor.dart';

/// Triggers the host app's OIDC refresh; returns the refreshed id token.
typedef OidcRefreshTrigger = Future<String?> Function();

/// Throws once the session that started the exchange has ended.
typedef SessionCheck = void Function();

/// What one exchange keeps across its attempts.
typedef _Exchange = ({Uri platformUrl, SessionCheck ensureCurrent});

/// Exchanges the current OIDC id token for a Drive access token, with one
/// retry after an OIDC refresh.
class DriveTokenExchanger {
  const DriveTokenExchanger({
    required this._exchangeTokenInteractor,
    required this._oidcTokenGetter,
    required this._oidcRefreshTrigger,
  });

  final ExchangeDriveTokenInteractor _exchangeTokenInteractor;
  final String? Function() _oidcTokenGetter;
  final OidcRefreshTrigger _oidcRefreshTrigger;

  /// [ensureCurrent] runs after every await, so an ended session reads no
  /// further OIDC token and exchanges nothing.
  Future<String> exchange(Uri platformUrl, {required SessionCheck ensureCurrent}) async {
    final oidcToken = _oidcTokenGetter();
    if (oidcToken == null) throw WorkplaceTokenUnavailableException('OIDC token is unavailable');
    final accessToken = await _exchangeAccessToken(
      (platformUrl: platformUrl, ensureCurrent: ensureCurrent),
      oidcToken,
    );
    if (accessToken == null || accessToken.trim().isEmpty) throw WorkplaceTokenUnavailableException('Drive access token exchange failed');
    return accessToken;
  }

  Future<String?> _exchangeAccessToken(
    _Exchange exchange,
    String oidcToken, {
    bool refreshAttempted = false,
  }) async {
    final result = await _requestAccessToken(exchange.platformUrl, oidcToken);
    exchange.ensureCurrent();
    return result.fold(
      (failure) => _triggerRefreshOIDCToken(
        exchange,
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
  Future<String?> _triggerRefreshOIDCToken(
    _Exchange exchange, {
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
      return _exchangeAccessToken(exchange, currentToken, refreshAttempted: true);
    }

    final refreshedToken = await _refreshOIDCToken(exchange.ensureCurrent);
    // Trace level: rides into Sentry as a breadcrumb on _failWith.
    logTrace(
      'DriveTokenExchanger::_triggerRefreshOIDCToken',
      extras: {
        'refreshReturnedToken': refreshedToken != null,
        'refreshReturnedSameToken': refreshedToken == failedToken,
      },
      webConsoleEnabled: true,
    );
    // IdP may omit id_token on refresh; retrying then would just re-401.
    if (refreshedToken == null || refreshedToken == failedToken) throw failure;

    return _exchangeAccessToken(exchange, refreshedToken, refreshAttempted: true);
  }

  Future<String?> _refreshOIDCToken(SessionCheck ensureCurrent) async {
    try {
      return await _oidcRefreshTrigger();
    } finally {
      // Also on a failure: an ended session's must not reach the next one.
      ensureCurrent();
    }
  }

  // RFC 8693 invalid_grant is 400; token_exchange has also answered 401.
  bool _isStaleSubjectToken(Object failure) {
    if (failure is! DioException) return false;
    final statusCode = failure.response?.statusCode;
    return statusCode == 400 || statusCode == 401;
  }
}
