import 'package:workplace/domain/entity/drive_token_lease.dart';
import 'package:workplace/domain/entity/workplace_access_mode.dart';

/// A bearer mode whose lease never ends; renewing fails unless [renewer] is set.
BearerTokenAccessMode bearerMode(String token, {DriveTokenRenewer? renewer}) =>
    BearerTokenAccessMode(DriveTokenLease(
      token,
      generation: 0,
      ensureCurrent: (_) {},
      renewer: renewer ?? (_) async => throw StateError('This lease cannot renew'),
    ));
