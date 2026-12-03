import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/linagora_ecosystem_handler_registry.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/linagora_ecosystem/workplace_fqdn_ecosystem_handler.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/paywall/presentation/providers/premium_cta_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

class SettingsWorkplaceDiscovery extends GetxController {
  SettingsWorkplaceDiscovery(this._settings);

  static const _timeout = Duration(seconds: 10);

  final ManageAccountDashBoardController _settings;
  late final Worker _sessionWorker;
  ProviderSubscription<Future<LinagoraEcosystem>>? _lookup;
  void Function()? _clearFallback;

  @override
  void onInit() {
    super.onInit();
    _sessionWorker = ever(_settings.accountId, (_) => unawaited(_discover()));
  }

  Future<void> _discover() async {
    final context = currentContext;
    final session = _settings.sessionCurrent;
    final accountId = _settings.accountId.value;
    if (_lookup != null || !_hasInputs(context, session, accountId)) return;

    try {
      final container = ProviderScope.containerOf(context!, listen: false);
      _publishSession(session!);
      if (container.read(workplaceFqdnProvider) != null) return;

      final jmapUrl = _settings.dynamicUrlInterceptors.jmapUrl?.trim();
      if (jmapUrl == null || jmapUrl.isEmpty) return;

      final ecosystem = await _fetchEcosystem(container, accountId!, jmapUrl);
      if (_isStale(container, session)) return;

      _applyFallback(container, session, ecosystem);
    } catch (error, stackTrace) {
      log(
        'Settings Workplace discovery failed',
        name: 'SettingsWorkplaceDiscovery',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _lookup?.close();
      _lookup = null;
    }
  }

  bool _hasInputs(BuildContext? context, Session? session, AccountId? accountId) {
    return context != null && session != null && accountId != null;
  }

  void _publishSession(Session session) {
    // A direct Settings load has no mailbox controller to publish its session.
    if (Get.find<ActiveAccountSource>().activeAccount == null) {
      Get.find<ActiveAccountWriter>().applySession(session);
    }
  }

  Future<LinagoraEcosystem> _fetchEcosystem(
    ProviderContainer container,
    AccountId accountId,
    String jmapUrl,
  ) async {
    final lookup = container.listen(
      ecosystemProvider(accountId, jmapUrl).future,
      (_, __) {},
    );
    _lookup = lookup;
    return lookup.read().timeout(_timeout);
  }

  bool _isStale(ProviderContainer container, Session session) {
    final active = Get.find<ActiveAccountSource>().activeAccount;
    final sameUser = active?.session.username == session.username;
    return isClosed || !sameUser || container.read(workplaceFqdnProvider) != null;
  }

  void _applyFallback(
    ProviderContainer container,
    Session session,
    LinagoraEcosystem ecosystem,
  ) {
    final registry = container.read(linagoraEcosystemHandlerRegistryProvider);
    final handler = WorkplaceFqdnEcosystemHandler(
      ref: registry.ref,
      resolveOwnerEmail: () => session.username.value,
    );
    handler.onEcosystemLoaded(ecosystem);
    registry.owner = this;
    _clearFallback = () {
      if (registry.ref.mounted && identical(registry.owner, this)) {
        handler.onEcosystemCleared();
        registry.owner = null;
      }
    };
  }

  @override
  void onClose() {
    _sessionWorker.dispose();
    _lookup?.close();
    _lookup = null;
    final clearFallback = _clearFallback;
    if (clearFallback != null) {
      // Route disposal can run while Riverpod is protecting widget teardown.
      unawaited(Future.microtask(clearFallback));
    }
    super.onClose();
  }
}
