
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model/oidc/response/oidc_user_info.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_user_info_notifier.dart';

class TwakeAppManager {
  TwakeAppManager({ProviderContainer? container})
      : _container = container ?? appProviderContainer;

  /// Holds the Workplace FQDN of the user info, so the two copies of one
  /// `/userInfo` answer are always set and forgotten together.
  final ProviderContainer _container;
  bool _hasComposer = false;
  bool _isExecutingBeforeReconnect = false;
  OidcUserInfo? _oidcUserInfo;
  Future<void>? _clearingDataFuture;

  /// Serialises cache teardown so only one run is ever in flight.
  Future<void> runClearDataOnce(Future<void> Function() clearData) {
    return _clearingDataFuture ??= clearData().whenComplete(() {
      _clearingDataFuture = null;
    });
  }

  void setHasComposer(bool value) => _hasComposer = value;

  bool get hasComposer => _hasComposer;

  void setExecutingBeforeReconnect(bool value) => _isExecutingBeforeReconnect = value;

  bool get isExecutingBeforeReconnect => _isExecutingBeforeReconnect;

  void setOidcUserInfo(OidcUserInfo value) {
    _oidcUserInfo = value;
    _container
        .read(workplaceFqdnUserInfoProvider.notifier)
        .setFqdn(value.workplaceFqdn);
  }

  /// The next sign-in may be a basic-auth user with no Workplace of its own.
  void clearOidcUserInfo() {
    _oidcUserInfo = null;
    _container.read(workplaceFqdnUserInfoProvider.notifier).setFqdn(null);
  }

  OidcUserInfo? get oidcUserInfo => _oidcUserInfo;
}
