import 'dart:async';

import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/push/state_change.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/riverpod_active_account_source.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/repository/identity_creator_repository.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/network/linagora_ecosystem_api.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/save_to_drive_config.dart';
import 'package:tmail_ui_user/features/manage_account/domain/repository/identity_repository.dart';
import 'package:tmail_ui_user/features/manage_account/domain/repository/manage_account_repository.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_bindings.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/identities_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/services/settings_workplace_discovery.dart';
import 'package:tmail_ui_user/features/quotas/domain/use_case/get_quotas_interactor.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/remote_exception_thrower.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_ecosystem_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';

import '../../../fixtures/base_controller_fixtures.dart';
import '../../../fixtures/delegation_fixtures.dart';

const _jmapUrl = 'https://mail.example.com';
const _workplaceUrl = 'https://drive.example.com';

class _EcosystemApi extends Fake implements LinagoraEcosystemApi {
  final response = Completer<LinagoraEcosystem>();
  final requests = <String>[];

  @override
  Future<LinagoraEcosystem> getLinagoraEcosystem(String baseUrl) {
    requests.add(baseUrl);
    return response.future;
  }
}

class _ManageAccountRepository extends Fake implements ManageAccountRepository {
  @override
  Future<PreferencesSetting> getLocalSettings() async =>
      PreferencesSetting([SaveToDriveConfig(isEnabled: true)]);
}

class _IdentityRepository extends Fake implements IdentityRepository {}
class _IdentityCreatorRepository extends Fake implements IdentityCreatorRepository {}
class _GetSessionInteractor extends Fake implements GetSessionInteractor {}
class _GetOidcUserInfoInteractor extends Fake implements GetOidcUserInfoInteractor {}
class _UpdateAccountCacheInteractor extends Fake implements UpdateAccountCacheInteractor {}

class _GetAuthenticatedAccountInteractor extends Fake
    implements GetAuthenticatedAccountInteractor {
  @override
  Stream<Either<Failure, Success>> execute({StateChange? stateChange}) =>
      const Stream.empty();
}

class _GetQuotasInteractor extends Fake implements GetQuotasInteractor {
  @override
  Stream<Either<Failure, Success>> execute(AccountId accountId) =>
      const Stream.empty();
}

void main() {
  late ProviderContainer container;
  late _EcosystemApi ecosystemApi;

  setUp(() async {
    BaseControllerFixtures.registerDependencies();
    Get.replace<DynamicUrlInterceptors>(DynamicUrlInterceptors()..setJmapUrl(_jmapUrl));
    Get.put<ManageAccountRepository>(_ManageAccountRepository());
    Get.put<IdentityRepository>(_IdentityRepository());
    Get.put<IdentityCreatorRepository>(_IdentityCreatorRepository());
    Get.put<GetSessionInteractor>(_GetSessionInteractor());
    Get.put<GetOidcUserInfoInteractor>(_GetOidcUserInfoInteractor());
    Get.put<UpdateAccountCacheInteractor>(_UpdateAccountCacheInteractor());
    Get.put<GetAuthenticatedAccountInteractor>(_GetAuthenticatedAccountInteractor());
    Get.put<GetQuotasInteractor>(_GetQuotasInteractor());
    Get.put(BeforeReconnectManager());
    Get.put(RemoteExceptionThrower());
    SharedPreferences.setMockInitialValues({});
    Get.put(await SharedPreferences.getInstance());
    PlatformInfo.isTestingForWeb = true;
  });

  tearDown(() async {
    await Get.delete<SettingsWorkplaceDiscovery>(force: true);
    await Get.delete<IdentitiesController>(force: true);
    await Get.delete<ManageAccountDashBoardController>(force: true);
    Get.reset();
    PlatformInfo.isTestingForWeb = false;
    appProviderContainer.invalidate(localSettingsProvider);
  });

  Future<void> reloadSettings(WidgetTester tester, {bool fqdnResolved = false}) async {
    ecosystemApi = _EcosystemApi();
    Get.put<LinagoraEcosystemApi>(ecosystemApi);
    container = ProviderContainer();
    addTearDown(container.dispose);
    final accountSource = RiverpodActiveAccountSource(container);
    Get.put<ActiveAccountSource>(accountSource);
    Get.put<ActiveAccountWriter>(accountSource);
    container.read(localSettingsProvider.notifier)
        .update(await Get.find<ManageAccountRepository>().getLocalSettings());
    if (fqdnResolved) {
      container.read(workplaceFqdnEcosystemProvider.notifier).setFqdn(_workplaceUrl);
    }
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const GetMaterialApp(home: SizedBox.shrink()),
    ));
    ManageAccountDashBoardBindings().dependencies();

    final blobCapability = SessionExtensions.linagoraUnauthenticatedBlobAccessCapability;
    final session = DelegationFixtures.sessionWithBobCapabilities(
      {}, myExtraCapabilities: {blobCapability},
    );
    session.capabilities[blobCapability] = DefaultCapability(<String, dynamic>{});
    // The VM test has no browser origin for Settings menu history updates.
    PlatformInfo.isTestingForWeb = false;
    try {
      Get.find<ManageAccountDashBoardController>().handleReloaded(session);
    } finally {
      PlatformInfo.isTestingForWeb = true;
    }
    await tester.pump();
  }

  SaveToDriveAvailability availability() => container.read(saveToDriveAvailabilityProvider);

  testWidgets('direct Settings discovery enables Save to Drive', (tester) async {
    await reloadSettings(tester);
    expect(availability(), SaveToDriveAvailability.empty);
    expect(ecosystemApi.requests, [_jmapUrl]);

    ecosystemApi.response.complete(LinagoraEcosystem.deserialize({
      'workplaceFqdnFallback': _workplaceUrl,
    }));
    await tester.pump();

    expect(container.read(workplaceFqdnProvider), _workplaceUrl);
    expect(availability().canSave, isTrue);
    expect(availability().platformUrl, Uri.parse(_workplaceUrl));
  });

  testWidgets('direct Settings reuses the resolved FQDN', (tester) async {
    await reloadSettings(tester, fqdnResolved: true);

    expect(ecosystemApi.requests, isEmpty);
    expect(availability().canSave, isTrue);
  });

  testWidgets('an ecosystem failure leaves Save to Drive hidden', (tester) async {
    await reloadSettings(tester);
    expect(ecosystemApi.requests, [_jmapUrl]);

    ecosystemApi.response.completeError(StateError('Ecosystem unavailable'));
    await tester.pump();

    expect(container.read(workplaceFqdnProvider), isNull);
    expect(availability(), SaveToDriveAvailability.empty);
  });

  testWidgets('an ecosystem timeout ignores a late response', (tester) async {
    await reloadSettings(tester);
    expect(ecosystemApi.requests, [_jmapUrl]);
    await tester.pump(const Duration(minutes: 1));

    ecosystemApi.response.complete(LinagoraEcosystem.deserialize({
      'workplaceFqdnFallback': _workplaceUrl,
    }));
    await tester.pump();

    expect(container.read(workplaceFqdnProvider), isNull);
    expect(availability(), SaveToDriveAvailability.empty);
  });
}
