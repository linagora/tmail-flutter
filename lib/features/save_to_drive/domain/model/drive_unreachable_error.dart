import 'package:dio/dio.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';

/// Offline, a failed token exchange or a dropped connection: expected, not a Sentry error.
bool isDriveUnreachableError(Object error) =>
    error is WorkplaceTokenUnavailableException ||
    error is DioException ||
    error is NetworkException ||
    error is WorkplaceExchangeTokenException;
