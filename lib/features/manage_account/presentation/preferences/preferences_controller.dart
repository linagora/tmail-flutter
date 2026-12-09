import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/sentry/sentry_manager.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_cached_mailboxes_interactor.dart';
import 'package:tmail_ui_user/features/base/base_controller.dart';
import 'package:tmail_ui_user/features/home/data/exceptions/session_exceptions.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/loader_status.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/sentry_ecosystem.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option_registry.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_local_settings_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/update_local_settings_state.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_local_settings_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/manage_account_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/experimental_preferences_revealed_provider.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/reveal_experimental_preferences_provider.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/get_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/update_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/domain/usecases/get_server_setting_interactor.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

class PreferencesController extends BaseController {
  PreferencesController(
    this._getServerSettingInteractor,
    this._getLocalSettingInteractor,
    this._preferenceOptionRegistry, {
    SentryEcosystem? sentryEcosystem,
    this._serverSettingsCache,
    this._getCachedMailboxesInteractor,
  }) : _sentryEcosystem = sentryEcosystem;

  final GetServerSettingInteractor _getServerSettingInteractor;
  final GetLocalSettingsInteractor _getLocalSettingInteractor;
  final PreferenceOptionRegistry _preferenceOptionRegistry;
  final SentryEcosystem? _sentryEcosystem;
  final ServerSettingsCache? _serverSettingsCache;
  final GetCachedMailboxesInteractor? _getCachedMailboxesInteractor;

  PreferenceOptionRegistry get registry => _preferenceOptionRegistry;

  /// A snapshot of all state the registered options read from.
  PreferencesContext get preferencesContext => (
        session: accountDashboardController.sessionCurrent,
        accountId: accountDashboardController.accountId.value,
        serverOptions: settingOption.value,
        localSettings: localSettings.value,
        isAIScribeAvailable: isAIScribeCapabilityAvailable,
        isAICapabilitySupported: isAICapabilitySupported,
        isLabelVisibilityEnabled:
            accountDashboardController.isLabelVisibilityEnabled.value,
        hasTeamMailbox: hasTeamMailbox.value,
      );

  Future<void> revealExperimentalPreferences() async {
    await appProviderContainer.read(revealExperimentalPreferencesProvider.future);
    appProviderContainer.invalidate(experimentalPreferencesRevealedProvider);
  }

  final settingOption = Rxn<TMailServerSettingOptions>();
  final localSettings = Rx<PreferencesSetting>(PreferencesSetting.initial());
  final hasTeamMailbox = RxBool(false);

  AppLifecycleListener? _appLifecycleListener;
  LoaderStatus _localSettingLoaderStatus = LoaderStatus.idle;

  bool get isLoading => viewState.value.fold(
    (failure) => false, 
    (success) => success is GettingServerSetting || success is UpdatingServerSetting);

  final accountDashboardController = Get.find<ManageAccountDashBoardController>();

  bool get isAICapabilitySupported {
    return accountDashboardController.isAICapabilitySupported;
  }

  bool get isAIScribeCapabilityAvailable {
    return accountDashboardController.isAIScribeCapabilityAvailable;
  }

  @override
  void onInit() {
    super.onInit();
    _getSettingOption();

    _appLifecycleListener ??= AppLifecycleListener(
      onResume: () {
        if (_localSettingLoaderStatus == LoaderStatus.loading) {
          return;
        }
        consumeState(_getLocalSettingInteractor.execute());
      },
    );
  }

  @override
  void handleSuccessViewState(Success success) {
    if (success is GetServerSettingSuccess) {
      _updateSettingOptionValue(newSettingOption: success.settingOption);
    } else if (success is UpdateServerSettingSuccess) {
      _handleUpdateServerSettingSuccess(success);
    } else if (success is GetLocalSettingsSuccess) {
      _localSettingLoaderStatus = LoaderStatus.completed;
      _updateLocalSettingOptionValue(success.preferencesSetting);
    } else if (success is UpdateLocalSettingsSuccess) {
      _updateLocalSettingOptionValue(success.preferencesSetting);
      appProviderContainer
          .read(localSettingsProvider.notifier)
          .update(success.preferencesSetting);
    } else if (success is GettingLocalSettingsState) {
      _localSettingLoaderStatus = LoaderStatus.loading;
    } else {
      super.handleSuccessViewState(success);
    }
  }

  @override
  void handleFailureViewState(Failure failure) {
    if (failure is GetServerSettingFailure) {
      _updateSettingOptionValue(newSettingOption: null);
    } else if (failure is GetLocalSettingsFailure) {
      _localSettingLoaderStatus = LoaderStatus.completed;
    } else if (failure is UpdateServerSettingFailure) {
      _handleUpdateServerSettingFailure();
    } else {
      super.handleFailureViewState(failure);
    }
  }

  @override
  void handleErrorViewState(Object error, StackTrace stackTrace) {
    super.handleErrorViewState(error, stackTrace);
    _localSettingLoaderStatus = LoaderStatus.completed;
  }

  void _handleUpdateServerSettingSuccess(UpdateServerSettingSuccess success) {
    final previousConsent = settingOption.value?.sentryUserOptIn;
    final hasOptedInToSentry = previousConsent != true &&
        success.settingOption.sentryUserOptIn == true;
    _updateSettingOptionValue(newSettingOption: success.settingOption);
    if (hasOptedInToSentry) {
      _logSentryOptInOnceReportingStarts(previousConsent);
    }
  }

  void _handleUpdateServerSettingFailure() {
    if (currentOverlayContext != null && currentContext != null) {
      appToast.showToastErrorMessage(
        currentOverlayContext!,
        AppLocalizations.of(currentContext!).an_error_occurred);
    }
  }

  void _updateSettingOptionValue({required TMailServerSettingOptions? newSettingOption}) {
    settingOption.value = newSettingOption;
    if (newSettingOption == null) return;

    _cacheServerSettings(newSettingOption);

    // Applied only once the server acknowledged the value. A null payload
    // means the fetch failed, not that the user cleared their choice, so the
    // consent already in effect must survive it.
    applySentryReportingConsent(_sentryEcosystem, newSettingOption.sentryUserOptIn);
  }

  void _cacheServerSettings(TMailServerSettingOptions options) {
    final accountId = accountDashboardController.accountId.value;
    if (accountId == null) return;

    _serverSettingsCache?.store(accountId, options);
  }

  /// Sentry is stopped until the opt-in is applied and the SDK finishes
  /// starting, so an event logged before then is silently dropped.
  void _logSentryOptInOnceReportingStarts(bool? previousConsent) {
    unawaited(SentryManager.instance.pendingLifecycleTransition.then((_) {
      logError(
        'User toggled Sentry reporting',
        extras: {
          'enabled': true,
          'previousConsent': previousConsent,
        },
      );
    }));
  }

  void _updateLocalSettingOptionValue(PreferencesSetting preferencesSetting) {
    localSettings.value = preferencesSetting;
  }

  // Read apart from viewState so the mailbox load does not hide the settings progress bar.
  Future<void> _checkTeamMailboxes(AccountId accountId) async {
    final session = accountDashboardController.sessionCurrent;
    // shortcut: unregistered after a web reload straight into Settings, so the option stays hidden then, use a Riverpod mailbox provider once one exists.
    final interactor = _getCachedMailboxesInteractor;
    if (session == null || interactor == null) return;
    final result = await interactor.execute(session, accountId).last;
    final success = result.fold((_) => null, (success) => success);
    if (!isClosed && success is GetAllMailboxSuccess) {
      hasTeamMailbox.value = success.mailboxList.any((mailbox) => mailbox.isTeamMailboxRoot);
    }
  }

  void _getSettingOption() {
    consumeState(_getLocalSettingInteractor.execute());
    final accountId = accountDashboardController.accountId.value;
    if (accountId != null) {
      consumeState(_getServerSettingInteractor.execute(accountId));
      unawaited(_checkTeamMailboxes(accountId));
    } else {
      consumeState(Stream.value(Left(GetServerSettingFailure(NotFoundAccountIdException()))));
    }
  }

  void updateStateSettingOption(PreferenceOption option, bool currentValue) {
    consumeState(
      option.toggle(currentValue: currentValue, context: preferencesContext),
    );
  }

  @override
  void onClose() {
    _appLifecycleListener?.dispose();
    super.onClose();
  }
}
