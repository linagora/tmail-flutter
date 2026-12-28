import 'dart:collection';
import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:contact/contact/model/capability_contact.dart';
import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/html_transformer/dom/normalize_line_height_in_style_transformer.dart';
import 'package:core/presentation/utils/html_transformer/dom/sanitize_hyper_link_tag_in_html_transformers.dart';
import 'package:core/presentation/utils/html_transformer/transform_configuration.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/button/tmail_button_widget.dart';
import 'package:core/utils/html/html_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:cross_file/cross_file.dart';
import 'package:dartz/dartz.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rich_text_composer/rich_text_composer.dart';
import 'package:html_editor_enhanced/html_editor.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/autocomplete/auto_complete_pattern.dart';
import 'package:server_settings/server_settings/capability_server_settings.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:labels/model/label.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/email_property.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:model/extensions/account_id_extensions.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:model/mailbox/expand_mode.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/upload/file_info.dart';
import 'package:tmail_ui_user/features/base/before_reconnect_manager.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/caching/utils/cache_utils.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/forbidden_to_send_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/invalid_recipients_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/set_method_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/repository/composer_repository.dart';
import 'package:tmail_ui_user/features/composer/domain/state/get_autocomplete_state.dart';
import 'package:tmail_ui_user/features/composer/domain/state/save_email_as_drafts_state.dart';
import 'package:tmail_ui_user/features/composer/domain/state/send_email_state.dart';
import 'package:tmail_ui_user/features/composer/domain/state/update_email_drafts_state.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/ai_scribe/handle_ai_scribe_in_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/team_mailbox_sender_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/delegate_sender_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegate_send_right.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/delegated_send_mode_provider.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/get_delegated_accounts_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_account_providers.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegated_send_as_provider.dart';
import 'package:delegation/model/delegated_account.dart';
import 'package:fake_async/fake_async.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu/popup_menu_item_action_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/popup_menu_item_composer_type_action.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/handle_open_context_menu_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/draft_answering_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/restricted_distribution_composer_extension.dart';
import 'package:tmail_ui_user/features/email/domain/exceptions/email_exceptions.dart';
import 'package:tmail_ui_user/features/email/domain/state/transform_html_email_content_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/get_email_content_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/update_template_email_state.dart' show UpdateTemplateEmailSuccess;
import 'package:tmail_ui_user/features/composer/domain/usecases/create_new_and_save_email_to_drafts_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/create_new_and_send_email_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/download_image_as_base64_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/save_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/auto_create_tag_for_recipients_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/prefix_recipient_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/handle_recipients_collapsed_extensions.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/update_screen_display_mode_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_list_identities_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/sanitize_signature_in_email_content_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/create_email_request.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/model/sending_email.dart';
import 'package:tmail_ui_user/features/server_settings/presentation/bridge/server_settings_cache.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/features/upload/presentation/validator/attachment_upload_validation_service.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/base/widget/popup_menu_overlay_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/sent_by_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view.dart' as mobile_composer;
import 'package:tmail_ui_user/features/composer/presentation/composer_view_web.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_mobile_tablet_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_web_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/handle_keyboard_shortcut_actions_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/handle_mobile_auto_save_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/get_draft_mailbox_id_for_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/refresh_composer_attachments_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_email_content_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_email_request_read_receipt_flag_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_selected_identity_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_capabilities.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/drive_attachment_handler.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/web_composer_reload_cache_handler.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/web_composer_reload_snapshot_builder.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/formatting_options_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/saved_composing_email.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/screen_display_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/composer_auto_save_notifier.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/domain_activation_pending_dialog.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/saving_message_dialog_view.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/get_email_content_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/print_email_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/save_template_email_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/transform_html_email_content_interactor.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/presentation/label_controller.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/datasource_impl/composer_session_cache_datasource_impl.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/repository/composer_reload_cache_repository_impl.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/save_composer_reload_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/draggable_app_state.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/ai_scribe_config.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/riverpod_account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/local/local_cache_managers_providers.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart';
import 'package:tmail_ui_user/features/paywall/presentation/paywall_launcher.dart';
import 'package:tmail_ui_user/features/paywall/presentation/providers/premium_cta_provider.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/get_server_setting_state.dart';
import 'package:tmail_ui_user/features/server_settings/domain/usecases/get_server_setting_interactor.dart';
import 'package:tmail_ui_user/features/upload/domain/usecases/local_file_picker_interactor.dart';
import 'package:tmail_ui_user/features/upload/domain/usecases/local_image_picker_interactor.dart';
import 'package:tmail_ui_user/features/upload/presentation/controller/upload_controller.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/drive_oversize_transfer_state.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/upload_file_state.dart';
import 'package:tmail_ui_user/features/upload/presentation/providers/drive_oversize_transfer_notifier.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/cache_exception_thrower.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/universal_import/html_stub.dart' as html;
import 'package:tmail_ui_user/main/providers/workplace/drive_attachment_uri_value_notifier_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/drive_oversize_uploader_provider.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';
import 'package:universal_html/html.dart' as browser_html;
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/domain/entity/drive_document.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/domain/usecase/exchange_drive_token_interactor.dart';
import 'package:workplace/domain/usecase/upload_drive_file_interactor.dart';
import 'package:workplace/presentation/model/drive_pick_state.dart';

import '../../../fixtures/account_fixtures.dart';
import '../../../fixtures/capturing_log_handler.dart';
import '../../../fixtures/delegated_to_me_fakes.dart';
import '../../../fixtures/composer_restricted_distribution_fixtures.dart';
import '../../../fixtures/delegation_fixtures.dart';
import '../../../fixtures/recording_paywall_launcher.dart';
import '../../../fixtures/session_fixtures.dart';
import '../../../fixtures/widget_fixtures.dart';
import '../../../mocks/mock_web_view_platform.dart';
import 'composer_controller_test.mocks.dart';
import '../../../fixtures/account_identities_fixtures.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

class MockRichTextWebController extends Mock implements RichTextWebController {
  final _editorController = MockHtmlEditorController();

  @override
  Rx<FormattingOptionsState> get formattingOptionsState => 
    FormattingOptionsState.disabled.obs;

  @override
  bool get isFormattingOptionsEnabled => formattingOptionsState.value == FormattingOptionsState.enabled;

  @override
  HtmlEditorController get editorController => _editorController;

  bool isCodeViewOnForTest = false;

  @override
  bool get codeViewEnabled => isCodeViewOnForTest;

  bool isCodeViewBusyForTest = false;

  @override
  bool get isCodeViewBusy => isCodeViewBusyForTest;

  @override
  Future<void> setEnableCodeView() async {}
}

class MockLabelController extends Mock implements LabelController {
  @override
  RxList<Label> get labels => RxList([]);

  @override
  Rx<ExpandMode> get labelListExpandMode => Rx(ExpandMode.EXPAND);
}

class MockMailboxDashBoardController extends Mock implements MailboxDashBoardController {
  ComposerManager? currentComposerManager;

  @override
  ComposerManager get composerManager => currentComposerManager!;

  // Not an urgent session error: the Drive recovery falls through to its failure toast.
  @override
  bool validateUrgentException(dynamic exception) => false;

  @override
  final DynamicUrlInterceptors dynamicUrlInterceptors =
      DynamicUrlInterceptors()..setJmapUrl('https://jmap.domain.tld');

  @override
  InternalFinalCallback<void> get onStart => mockControllerCallback();
  @override
  InternalFinalCallback<void> get onDelete => mockControllerCallback();

  // Overridable so a test can reproduce a session torn down mid-logout.
  @override
  AccountId? currentAccountId = AccountFixtures.aliceAccountId;
  @override
  Session? currentSession = SessionFixtures.aliceSession;

  /// Override instead of `when`: non-nullable mixin getter cannot be stubbed safely.
  ShownAccountCapabilities shownAccountCapabilitiesOverride =
      ShownAccountCapabilities.of(null);

  @override
  ShownAccountCapabilities get shownAccountCapabilities =>
      shownAccountCapabilitiesOverride;

  @override
  Rxn<AccountId> get accountId => Rxn(currentAccountId);
  /// The shown mailbox when it is not my own account.
  AccountId? shownAccountIdOverride;

  // Composer reads the shown mailbox through activeAccountId (ADR-0114).
  @override
  AccountId? get activeAccountId => shownAccountIdOverride ?? currentAccountId;
  @override
  Session? get sessionCurrent => currentSession;


  final RxString _ownEmailAddress =
      SessionFixtures.aliceSession.getOwnEmailAddressOrEmpty().obs;

  /// When set, the session owner of the shown mailbox (empty for username-only).
  String? sessionOwnerEmailAddress;

  @override
  RxString get ownEmailAddress => _ownEmailAddress;

  @override
  String get ownerEmailAddress {
    final shown = sessionOwnerEmailAddress ?? _ownEmailAddress.value;
    if (shown.isNotEmpty) return shown;
    if (activeAccountId == null || activeAccountId == accountId.value) {
      return _ownEmailAddress.value;
    }
    return '';
  }

  @override
  Set<String> get ownerEmailAddresses {
    final address = ownerEmailAddress;
    return {if (address.isNotEmpty) address};
  }

  @override
  Rxn<DraggableAppState> get attachmentDraggableAppState => Rxn(DraggableAppState.inActive);
  @override
  bool get isAttachmentDraggableAppActive => attachmentDraggableAppState.value == DraggableAppState.active;

  final Rxn<DraggableAppState> _localFileDraggableAppState = Rxn(DraggableAppState.inActive);
  @override
  Rxn<DraggableAppState> get localFileDraggableAppState => _localFileDraggableAppState;
  @override
  bool get isLocalFileDraggableAppActive => localFileDraggableAppState.value == DraggableAppState.active;

  @override
  Map<Role, MailboxId> get mapDefaultMailboxIdByRole => {PresentationMailbox.roleDrafts: MailboxId(Id('value'))};

  @override
  String get baseDownloadUrl => '';

  @override
  int get minInputLengthAutocomplete => AppConfig.defaultMinInputLengthAutocomplete;

  Map<MailboxId, PresentationMailbox> mailboxesOverride = {};

  @override
  Map<MailboxId, PresentationMailbox> get mapMailboxById => mailboxesOverride;

  @override
  RxBool get isAppGridDialogDisplayed => false.obs;

  @override
  RxBool get isDrawerOpened => false.obs;

  @override
  RxBool get isContextMenuOpened => false.obs;

  @override
  RxBool get isPopupMenuOpened => false.obs;

  @override
  Rx<AIScribeConfig> get cachedAIScribeConfig => AIScribeConfig.initial().obs;

  /// Accounts whose AI capability has a Scribe endpoint.
  Set<AccountId> scribeEndpointAccountIds = {};

  @override
  bool isAIScribeEndpointAvailable({Session? session, AccountId? accountId}) {
    return scribeEndpointAccountIds.contains(accountId);
  }

  @override
  bool validateSendingEmailFailedWhenNetworkIsLostOnMobile(dynamic failure) => false;

  @override
  LabelController get labelController => MockLabelController();
}

class _MockComposerManager extends Mock implements ComposerManager {
  @override
  final Queue<String> composerIdsQueue = Queue<String>();

  @override
  int getComposerIndex(String id) => 0;
}

typedef _OverQuotaPremiumTestCase = ({
  String description,
  String? paywallTemplate,
  bool shouldOfferIncreaseSpace,
});

typedef _OverQuotaDraftDependencies = ({
  ComposerController controller,
  MockRichTextWebController richTextWebController,
  MockUploadController uploadController,
  MockComposerRepository composerRepository,
  MockCreateNewAndSaveEmailToDraftsInteractor saveDraftInteractor,
  String emailContent,
  Attachment attachment,
});

RecordingPaywallLauncher _arrangeOverQuotaDraftScenario(
  _OverQuotaDraftDependencies dependencies,
) {
  PlatformInfo.isTestingForWeb = true;
  addTearDown(() => PlatformInfo.isTestingForWeb = false);
  InAppWebViewPlatform.instance = MockWebViewPlatform();
  final paywallLauncher = RecordingPaywallLauncher();
  when(dependencies.uploadController.uploadInlineViewState).thenReturn(
    Rx(Right(UIState.idle)));
  when(dependencies.uploadController.listUploadAttachments).thenReturn(
    RxList<UploadFileState>());
  when(dependencies.uploadController.attachmentsUploaded).thenReturn(
    [dependencies.attachment],
  );
  when(dependencies.composerRepository.removeCollapsedExpandedSignatureEffect(
    emailContent: anyNamed('emailContent'),
  )).thenAnswer((_) async => dependencies.emailContent);
  when(dependencies.saveDraftInteractor.execute(
    createEmailRequest: anyNamed('createEmailRequest'),
    cancelToken: anyNamed('cancelToken'),
  )).thenAnswer((_) => Stream.value(
    Left(SaveEmailAsDraftsFailure(SetMethodException({
      Id('draft'): SetError(SetError.overQuota),
    }))),
  ));
  return paywallLauncher;
}

Future<AppLocalizations> _pumpOverQuotaDraftFailure(
  WidgetTester tester,
  _OverQuotaDraftDependencies dependencies,
  _OverQuotaPremiumTestCase testCase,
  RecordingPaywallLauncher paywallLauncher,
) async {
  Get.put(dependencies.controller);
  dependencies.controller.richTextWebController =
      dependencies.richTextWebController;
  dependencies.controller.setTextEditorWeb(dependencies.emailContent);
  dependencies.controller.composerArguments.value = ComposerArguments();

  final providerContainer = ProviderContainer(overrides: [
    paywallLauncherProvider.overrideWithValue(paywallLauncher),
    premiumCtaProvider.overrideWith((ref, _) {
      final paywallTemplate = testCase.paywallTemplate;
      return paywallTemplate == null
          ? const PremiumCtaUnavailable(
              PremiumCtaUnavailableReason.paywallNotConfigured,
            )
          : PremiumCtaAvailable(Uri.parse(paywallTemplate));
    }),
  ]);
  addTearDown(providerContainer.dispose);
  await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
    child: const Stack(children: [ComposerView()]),
    providerContainer: providerContainer,
  ));
  await tester.pump();

  final saveAsDraftButton = find.ancestor(
    of: find.byType(InkWell),
    matching: find.byWidgetPredicate(
      (widget) => widget is TMailButtonWidget
        && widget.icon == ImagePaths().icSaveToDraft,
    ),
  );
  await tester.tap(saveAsDraftButton);
  await tester.pump();
  await untilCalled(dependencies.saveDraftInteractor.execute(
    createEmailRequest: anyNamed('createEmailRequest'),
    cancelToken: anyNamed('cancelToken'),
  ));
  await tester.pumpAndSettle();

  return AppLocalizations.of(tester.element(find.byType(ComposerView)));
}

Future<void> _verifyOverQuotaPremiumAction(
  WidgetTester tester,
  _OverQuotaPremiumTestCase testCase,
  AppLocalizations appLocalizations,
  RecordingPaywallLauncher paywallLauncher,
) async {
  expect(
    find.text(appLocalizations.increaseYourSpace),
    testCase.shouldOfferIncreaseSpace ? findsOneWidget : findsNothing,
  );
  expect(find.text(appLocalizations.edit), findsOneWidget);
  expect(find.text(appLocalizations.closeAnyway), findsNothing);

  await tester.tap(find.text(
    testCase.shouldOfferIncreaseSpace
        ? appLocalizations.increaseYourSpace
        : appLocalizations.edit,
  ));
  await tester.pumpAndSettle();

  expect(
    paywallLauncher.launchCount,
    testCase.shouldOfferIncreaseSpace ? 1 : 0,
  );
  expect(
    paywallLauncher.launchedDestination,
    testCase.paywallTemplate == null
        ? null
        : Uri.parse(testCase.paywallTemplate!),
  );
}

/// Readable, so it is not a folder, but its size lookup fails.
class _SizeFailingXFile extends XFile {
  _SizeFailingXFile(super.path);

  @override
  Future<int> length() => Future.error(const FileSystemException('size lookup failed'));
}

/// Drops [files] on the composer and returns the error toast it shows,
/// closing the loading dialog when the drop fails inside it.
Future<String?> _dropAndCaptureErrorToast(
  WidgetTester tester,
  ComposerController controller,
  MockAppToast appToast,
  List<XFile> files,
) async {
  String? message;
  when(appToast.showToastErrorMessage(any, any)).thenAnswer(
    (invocation) => message = invocation.positionalArguments[1] as String,
  );

  await tester.runAsync(() async {
    late BuildContext context;
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      child: Builder(builder: (ctx) {
        context = ctx;
        return const SizedBox.shrink();
      }),
    ));
    await tester.pump();

    controller.onLocalFileDropZoneListener(
      context: context,
      details: DropDoneDetails(files: files, localPosition: Offset.zero, globalPosition: Offset.zero),
      maxWidth: 600,
    );

    for (var i = 0; i < 100 && message == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
      if (find.text('Close').evaluate().isNotEmpty) await tester.tap(find.text('Close'));
    }
  });
  return message;
}

/// Never reached: the runner below fails before any Workplace request.
class _UnusedWorkplaceRepository extends Fake implements WorkplaceRepository {}

/// Drive enabled, with a runner that has no OIDC token: the recovery takes
/// over, then fails its batch before sending anything.
ProviderContainer _buildDriveRecoveryContainer() {
  final repository = _UnusedWorkplaceRepository();
  return ProviderContainer(overrides: [
    driveAttachmentUriValueProvider.overrideWithValue(
      ValueNotifier<Uri?>(Uri.parse('https://platform.example.com')),
    ),
    driveOversizeUploaderProvider.overrideWithValue((
      runner: WorkplaceAccessModeRunner(
        exchangeTokenInteractor: ExchangeDriveTokenInteractor(repository),
        oidcTokenGetter: () => null,
        oidcRefreshTrigger: () async => null,
      ),
      interactor: UploadDriveFileInteractor(repository),
    )),
  ]);
}

/// The file names of every Drive batch the recovery starts in [container].
List<List<String>> _recordStartedDriveBatches(ProviderContainer container) {
  final batches = <List<String>>[];
  container.listen<List<DriveOversizeTransferState>>(driveOversizeTransferProvider, (previous, rows) {
    if ((previous?.isEmpty ?? true) && rows.isNotEmpty) {
      batches.add(rows.map((row) => row.fileName).toList());
    }
  });
  return batches;
}

@GenerateNiceMocks([
  // Base controller mock specs
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<ToastManager>(),
  MockSpec<TwakeAppManager>(),

  // Composer controller mock specs
  MockSpec<LocalFilePickerInteractor>(),
  MockSpec<LocalImagePickerInteractor>(),
  MockSpec<GetEmailContentInteractor>(),
  MockSpec<GetAllIdentitiesInteractor>(),
  MockSpec<UploadController>(fallbackGenerators: fallbackGenerators),
  MockSpec<SaveComposerCacheInteractor>(),
  MockSpec<DownloadImageAsBase64Interactor>(),
  MockSpec<TransformHtmlEmailContentInteractor>(),
  MockSpec<GetServerSettingInteractor>(),
  MockSpec<CreateNewAndSendEmailInteractor>(),
  MockSpec<CreateNewAndSaveEmailToDraftsInteractor>(),
  MockSpec<PrintEmailInteractor>(),
  MockSpec<ComposerRepository>(),
  MockSpec<SaveTemplateEmailInteractor>(),
  MockSpec<GetAutoCompleteInteractor>(),
  MockSpec<AttachmentUploadValidationService>(),

  // Additional Getx dependencies mock specs
  MockSpec<NetworkConnectionController>(fallbackGenerators: fallbackGenerators),
  MockSpec<BeforeReconnectManager>(),
  MockSpec<RichTextMobileTabletController>(fallbackGenerators: fallbackGenerators),
  MockSpec<CacheExceptionThrower>(),

  // Additional misc dependencies mock specs
  MockSpec<HtmlEditorApi>(),
  MockSpec<HtmlEditorController>(),
  MockSpec<InAppWebViewController>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Declaration base controller
  late MockCachingManager mockCachingManager;
  late MockLanguageCacheManager mockLanguageCacheManager;
  late MockAuthorizationInterceptors mockAuthorizationInterceptors;
  late MockDynamicUrlInterceptors mockDynamicUrlInterceptors;
  late MockDeleteCredentialInteractor mockDeleteCredentialInteractor;
  late MockLogoutOidcInteractor mockLogoutOidcInteractor;
  late MockDeleteAuthorityOidcInteractor mockDeleteAuthorityOidcInteractor;
  late MockAppToast mockAppToast;
  late MockUuid mockUuid;
  late MockToastManager mockToastManager;
  late MockTwakeAppManager mockTwakeAppManager;

  // Declaration composer controller
  late ComposerController? composerController;
  late MockLocalFilePickerInteractor mockLocalFilePickerInteractor;
  late MockLocalImagePickerInteractor mockLocalImagePickerInteractor;
  late MockGetEmailContentInteractor mockGetEmailContentInteractor;
  late MockGetAllIdentitiesInteractor mockGetAllIdentitiesInteractor;
  late MockUploadController mockUploadController;
  late MockSaveComposerCacheInteractor mockSaveComposerCacheInteractor;
  late MockDownloadImageAsBase64Interactor mockDownloadImageAsBase64Interactor;
  late MockTransformHtmlEmailContentInteractor mockTransformHtmlEmailContentInteractor;
  late MockGetServerSettingInteractor mockGetServerSettingInteractor;
  late MockCreateNewAndSendEmailInteractor mockCreateNewAndSendEmailInteractor;
  late MockCreateNewAndSaveEmailToDraftsInteractor mockCreateNewAndSaveEmailToDraftsInteractor;
  late MockPrintEmailInteractor mockPrintEmailInteractor;
  late MockComposerRepository mockComposerRepository;
  late MockSaveTemplateEmailInteractor mockSaveTemplateEmailInteractor;

  // Declaration Getx dependencies
  final mockMailboxDashBoardController = MockMailboxDashBoardController();
  final mockNetworkConnectionController = MockNetworkConnectionController();
  final mockBeforeReconnectManager = MockBeforeReconnectManager();
  final mockRichTextMobileTabletController = MockRichTextMobileTabletController();
  final mockRichTextWebController = MockRichTextWebController();
  final mockCacheExceptionThrower = MockCacheExceptionThrower();

  // Declaration misc dependencies
  late MockHtmlEditorApi mockHtmlEditorApi;

  ComposerController createComposerController({
    String? composerId,
    ComposerArguments? arguments,
  }) => ComposerController(
    mockLocalFilePickerInteractor,
    mockLocalImagePickerInteractor,
    mockGetEmailContentInteractor,
    mockUploadController,
    mockSaveComposerCacheInteractor,
    mockDownloadImageAsBase64Interactor,
    mockTransformHtmlEmailContentInteractor,
    mockGetServerSettingInteractor,
    mockCreateNewAndSendEmailInteractor,
    mockCreateNewAndSaveEmailToDraftsInteractor,
    mockPrintEmailInteractor,
    mockComposerRepository,
    mockSaveTemplateEmailInteractor,
    composerId: composerId,
    composerArgs: arguments,
  );

  /// Loads [identities] into the shared cache of [accountId], then forgets that request.
  Future<void> cacheIdentitiesOf(AccountId accountId, List<Identity> identities) async {
    when(mockGetAllIdentitiesInteractor.execute(any, accountId)).thenAnswer(
      (_) => Stream.value(Right(GetAllIdentitiesSuccess(identities, null))),
    );
    await Get.find<AccountIdentitiesSource>().refresh(DelegationFixtures.session(), accountId).last;
    clearInteractions(mockGetAllIdentitiesInteractor);
  }

  setUp(() {
    Get.testMode = true;

    // Mock base controller
    mockCachingManager = MockCachingManager();
    mockLanguageCacheManager = MockLanguageCacheManager();
    mockAuthorizationInterceptors = MockAuthorizationInterceptors();
    mockDynamicUrlInterceptors = MockDynamicUrlInterceptors();
    mockDeleteCredentialInteractor = MockDeleteCredentialInteractor();
    mockLogoutOidcInteractor = MockLogoutOidcInteractor();
    mockDeleteAuthorityOidcInteractor = MockDeleteAuthorityOidcInteractor();
    mockAppToast = MockAppToast();
    mockUuid = MockUuid();
    mockToastManager = MockToastManager();
    mockTwakeAppManager = MockTwakeAppManager();

    Get.put<CachingManager>(mockCachingManager);
    Get.put<LanguageCacheManager>(mockLanguageCacheManager);
    Get.put<AuthorizationInterceptors>(mockAuthorizationInterceptors);
    Get.put<AuthorizationInterceptors>(
      mockAuthorizationInterceptors,
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(mockDynamicUrlInterceptors);
    Get.put<DeleteCredentialInteractor>(mockDeleteCredentialInteractor);
    Get.put<LogoutOidcInteractor>(mockLogoutOidcInteractor);
    Get.put<DeleteAuthorityOidcInteractor>(mockDeleteAuthorityOidcInteractor);
    Get.put<AppToast>(mockAppToast);
    Get.put<ImagePaths>(ImagePaths());
    Get.put<ResponsiveUtils>(ResponsiveUtils());
    Get.put<Uuid>(mockUuid);
    Get.put<ToastManager>(mockToastManager);
    Get.put<TwakeAppManager>(mockTwakeAppManager);

    // Mock Getx controllers
    // Reset the shared drag state so it does not leak between tests.
    mockMailboxDashBoardController.localFileDraggableAppState.value = DraggableAppState.inActive;
    mockMailboxDashBoardController.sessionOwnerEmailAddress = null;
    mockMailboxDashBoardController.ownEmailAddress.value =
        SessionFixtures.aliceSession.getOwnEmailAddressOrEmpty();
    Get.put<MailboxDashBoardController>(mockMailboxDashBoardController);
    Get.put<NetworkConnectionController>(mockNetworkConnectionController);
    Get.put<BeforeReconnectManager>(mockBeforeReconnectManager);
    Get.put<RichTextMobileTabletController>(mockRichTextMobileTabletController);
    Get.put<CacheExceptionThrower>(mockCacheExceptionThrower);

    // Mock composer controller
    mockLocalFilePickerInteractor = MockLocalFilePickerInteractor();
    mockLocalImagePickerInteractor = MockLocalImagePickerInteractor();
    mockGetEmailContentInteractor = MockGetEmailContentInteractor();
    mockGetAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
    Get.put<GetAllIdentitiesInteractor>(mockGetAllIdentitiesInteractor);
    putAccountIdentitiesSource();
    putComposerRestrictedDistributionSource();
    mockUploadController = MockUploadController();
    mockSaveComposerCacheInteractor = MockSaveComposerCacheInteractor();
    mockDownloadImageAsBase64Interactor = MockDownloadImageAsBase64Interactor();
    mockTransformHtmlEmailContentInteractor = MockTransformHtmlEmailContentInteractor();
    mockGetServerSettingInteractor = MockGetServerSettingInteractor();
    mockCreateNewAndSendEmailInteractor = MockCreateNewAndSendEmailInteractor();
    mockCreateNewAndSaveEmailToDraftsInteractor = MockCreateNewAndSaveEmailToDraftsInteractor();
    mockPrintEmailInteractor = MockPrintEmailInteractor();
    mockComposerRepository = MockComposerRepository();
    mockSaveTemplateEmailInteractor = MockSaveTemplateEmailInteractor();

    composerController = createComposerController();

    mockHtmlEditorApi = MockHtmlEditorApi();
  });

  tearDown(() {
    Get.reset();
    composerController = null;
  });

  test(
    'ownEmailAddress falls back to the identity-derived address when the session username is not an email',
    () {
      mockMailboxDashBoardController.sessionOwnerEmailAddress = '';
      mockMailboxDashBoardController.ownEmailAddress.value = 'alice@domain.tld';

      expect(composerController!.ownEmailAddress, 'alice@domain.tld');
    },
  );

  group('ComposerController test:', () {
    Future<BuildContext> pumpSendContext(WidgetTester tester, {ProviderContainer? providerContainer}) async {
      late BuildContext capturedContext;
      await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: providerContainer,
        child: Builder(builder: (context) {
          capturedContext = context;
          return const SizedBox.shrink();
        }),
      ));
      await tester.pump();
      final validationService = MockAttachmentUploadValidationService();
      when(validationService.isExceededMaxSizeAttachmentsPerEmail()).thenReturn(false);
      when(mockUploadController.allUploadAttachmentsCompleted).thenReturn(true);
      when(mockCreateNewAndSendEmailInteractor.execute(
        createEmailRequest: anyNamed('createEmailRequest'),
      )).thenAnswer((_) => Stream.value(
        Left(SendEmailFailure(exception: ForbiddenToSendException())),
      ));
      composerController!
        ..attachmentUploadValidationService = validationService
        ..isEnableEmailSendButton.value = true
        ..subjectEmail.value = 'subject'
        ..isEmailBodyLoaded = true
        ..composerArguments.value = ComposerArguments();
      return capturedContext;
    }

    group('hash draft email test:', () {
      const emailContent = 'some email content';
      const emailSubject = 'some email subject';
      final toRecipient = EmailAddress('to', 'to@linagora.com');
      final ccRecipient = EmailAddress('cc', 'cc@linagora.com');
      final bccRecipient = EmailAddress('bcc', 'bcc@linagora.com');
      final replyToRecipient = EmailAddress('replyTo', 'replyTo@linagora.com');
      final identity = Identity();
      final attachment = Attachment();
      const alwaysReadReceiptEnabled = false;
      const isMarkAsImportant = false;

      group('email action type is EmailActionType.compose:', () {
        test(
          'Should update _savedEmailDraftHash\n'
          'When screenDisplayMode is normal',
        () async {
          // arrange
          final composerArguments = ComposerArguments(
            emailActionType: EmailActionType.compose,
            displayMode: ScreenDisplayMode.normal,
            selectedIdentityId: identity.id,
          );
          composerController?.composerArguments.value = composerArguments;
          composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
          composerController?.subjectEmail.value = emailSubject;
          composerController?.listToEmailAddress = [toRecipient];
          composerController?.listCcEmailAddress = [ccRecipient];
          composerController?.listBccEmailAddress = [bccRecipient];
          composerController?.listReplyToEmailAddress = [replyToRecipient];
          composerController?.hasRequestReadReceipt.value = alwaysReadReceiptEnabled;
          composerController?.isMarkAsImportant.value = isMarkAsImportant;
          composerController?.screenDisplayMode.value = composerArguments.displayMode;
          composerController?.currentEmailActionType = composerArguments.emailActionType;
          composerController?.listFromIdentities.value = [identity];

          when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
          when(mockHtmlEditorApi.getText()).thenAnswer((_) async => emailContent);
          when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) async => emailContent);

          final savedEmailDraft = SavedComposingEmail(
            content: emailContent,
            subject: emailSubject,
            toRecipients: {toRecipient},
            ccRecipients: {ccRecipient},
            bccRecipients: {bccRecipient},
            replyToRecipients: {replyToRecipient},
            identity: identity,
            attachments: [attachment],
            hasReadReceipt: alwaysReadReceiptEnabled,
            isMarkAsImportant: isMarkAsImportant,
          );
          
          // act
          composerController?.setupSelectedIdentity();

          await untilCalled(mockHtmlEditorApi.onDocumentChanged());
          await untilCalled(mockHtmlEditorApi.getText());
          await untilCalled(
              mockComposerRepository.removeCollapsedExpandedSignatureEffect(
                  emailContent: anyNamed('emailContent')));

          // assert
          expect(
            composerController?.savedEmailDraftHash,
            equals(savedEmailDraft.asString().hashCode),
          );
        });

        test(
          'Should update _savedEmailDraftHash\n'
          'When screenDisplayMode is minimize',
        () async {
          // arrange
          final composerArguments = ComposerArguments(
            emailActionType: EmailActionType.compose,
            displayMode: ScreenDisplayMode.minimize,
            selectedIdentityId: identity.id,
          );
          composerController?.composerArguments.value = composerArguments;
          composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
          composerController?.subjectEmail.value = emailSubject;
          composerController?.listToEmailAddress = [toRecipient];
          composerController?.listCcEmailAddress = [ccRecipient];
          composerController?.listBccEmailAddress = [bccRecipient];
          composerController?.listReplyToEmailAddress = [replyToRecipient];
          composerController?.hasRequestReadReceipt.value = alwaysReadReceiptEnabled;
          composerController?.isMarkAsImportant.value = isMarkAsImportant;
          composerController?.screenDisplayMode.value = composerArguments.displayMode;
          composerController?.currentEmailActionType = composerArguments.emailActionType;
          composerController?.listFromIdentities.value = [identity];

          when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
          when(mockHtmlEditorApi.getText()).thenAnswer((_) async => emailContent);
          when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) async => emailContent);

          final savedEmailDraft = SavedComposingEmail(
            content: emailContent,
            subject: emailSubject,
            toRecipients: {toRecipient},
            ccRecipients: {ccRecipient},
            bccRecipients: {bccRecipient},
            replyToRecipients: {replyToRecipient},
            identity: identity,
            attachments: [attachment],
            hasReadReceipt: alwaysReadReceiptEnabled,
            isMarkAsImportant: isMarkAsImportant,
          );

          // act
          composerController?.setupSelectedIdentityWithoutApplySignature();

          await untilCalled(mockHtmlEditorApi.getText());
          await untilCalled(
              mockComposerRepository.removeCollapsedExpandedSignatureEffect(
                  emailContent: anyNamed('emailContent')));

          // assert
          expect(
            composerController?.savedEmailDraftHash,
            equals(savedEmailDraft.asString().hashCode),
          );
        });

        testWidgets(
          'Should update _savedEmailDraftHash\n'
          'When user click save draft button\n'
          'And SaveEmailAsDraftsSuccess is returned',
        (tester) async {
          await tester.runAsync(() async {
            // arrange
            PlatformInfo.isTestingForWeb = true;
            InAppWebViewPlatform.instance = MockWebViewPlatform();

            when(mockUploadController.uploadInlineViewState).thenReturn(
              Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(
              RxList<UploadFileState>());
            
            Get.put(composerController!);
            composerController?.richTextWebController = mockRichTextWebController;

            composerController?.setTextEditorWeb(emailContent);
            composerController?.subjectEmail.value = emailSubject;
            composerController?.listToEmailAddress = [toRecipient];
            composerController?.listCcEmailAddress = [ccRecipient];
            composerController?.listBccEmailAddress = [bccRecipient];
            composerController?.listReplyToEmailAddress = [replyToRecipient];
            when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
            when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
              emailContent: anyNamed('emailContent'),
            )).thenAnswer((_) async => emailContent);

            final selectedIdentity = Identity(id: IdentityId(Id('alice')));
            composerController?.identitySelected.value = selectedIdentity;
            composerController?.composerArguments.value = ComposerArguments();
            when(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')))
              .thenAnswer((_) => Stream.value(
                Right(SaveEmailAsDraftsSuccess(EmailId(Id('123')), null))));

            final savedEmailDraft = SavedComposingEmail(
              content: emailContent,
              subject: emailSubject,
              toRecipients: {toRecipient},
              ccRecipients: {ccRecipient},
              bccRecipients: {bccRecipient},
              replyToRecipients: {replyToRecipient},
              identity: selectedIdentity,
              attachments: [attachment],
              hasReadReceipt: false,
              isMarkAsImportant: false,
            );

            await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
              child: const Stack(children: [ComposerView()])));
            await tester.pump();
            
            // act
            final saveAsDraftButton = find.ancestor(
              of: find.byType(InkWell),
              matching: find.byWidgetPredicate(
                (widget) => widget is TMailButtonWidget
                  && widget.icon == ImagePaths().icSaveToDraft));
            await tester.tap(saveAsDraftButton);
            await tester.pump();
            await untilCalled(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')));
            // The dialog hands its result back after the interactor is called.
            await pumpEventQueue();
            
            // assert
            expect(
              composerController?.savedEmailDraftHash,
              equals(savedEmailDraft.asString().hashCode),
            );

            // tear down
            PlatformInfo.isTestingForWeb = false;
          });
        });

        testWidgets(
          'Should not offer to close the composer\n'
          'When save as draft fails',
        (tester) async {
          await tester.runAsync(() async {
            PlatformInfo.isTestingForWeb = true;
            InAppWebViewPlatform.instance = MockWebViewPlatform();

            when(mockUploadController.uploadInlineViewState).thenReturn(
              Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(
              RxList<UploadFileState>());

            Get.put(composerController!);
            composerController?.richTextWebController = mockRichTextWebController;

            composerController?.setTextEditorWeb(emailContent);
            composerController?.composerArguments.value = ComposerArguments();
            when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
            when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
              emailContent: anyNamed('emailContent'),
            )).thenAnswer((_) async => emailContent);
            when(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')))
              .thenAnswer((_) => Stream.value(
                Left(SaveEmailAsDraftsFailure(Exception()))));

            await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
              child: const Stack(children: [ComposerView()])));
            await tester.pump();

            final saveAsDraftButton = find.ancestor(
              of: find.byType(InkWell),
              matching: find.byWidgetPredicate(
                (widget) => widget is TMailButtonWidget
                  && widget.icon == ImagePaths().icSaveToDraft));
            await tester.tap(saveAsDraftButton);
            await tester.pump();
            await untilCalled(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')));
            await tester.pumpAndSettle();

            final appLocalizations = AppLocalizations.of(
              tester.element(find.byType(ComposerView)));
            expect(find.text(appLocalizations.closeAnyway), findsNothing);
            expect(find.text(appLocalizations.edit), findsOneWidget);

            PlatformInfo.isTestingForWeb = false;
          });
        });

        final overQuotaPremiumCases = [
          (
            description: 'Should hide increase space on web when paywall is unavailable',
            paywallTemplate: null,
            shouldOfferIncreaseSpace: false,
          ),
          (
            description: 'Should offer increase space on web when paywall is available',
            paywallTemplate: 'https://domain.tld/premium',
            shouldOfferIncreaseSpace: true,
          ),
        ];

        for (final testCase in overQuotaPremiumCases) {
          testWidgets(testCase.description, (tester) async {
            await tester.runAsync(() async {
              final dependencies = (
                controller: composerController!,
                richTextWebController: mockRichTextWebController,
                uploadController: mockUploadController,
                composerRepository: mockComposerRepository,
                saveDraftInteractor:
                    mockCreateNewAndSaveEmailToDraftsInteractor,
                emailContent: emailContent,
                attachment: attachment,
              );
              final paywallLauncher = _arrangeOverQuotaDraftScenario(
                dependencies,
              );
              final appLocalizations = await _pumpOverQuotaDraftFailure(
                tester,
                dependencies,
                testCase,
                paywallLauncher,
              );
              await _verifyOverQuotaPremiumAction(
                tester,
                testCase,
                appLocalizations,
                paywallLauncher,
              );
            });
          });
        }

        testWidgets(
          'Should still offer to close the composer\n'
          'When save as draft fails after user closes the composer',
        (tester) async {
          await tester.runAsync(() async {
            PlatformInfo.isTestingForWeb = true;
            InAppWebViewPlatform.instance = MockWebViewPlatform();

            when(mockUploadController.uploadInlineViewState).thenReturn(
              Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(
              RxList<UploadFileState>());

            Get.put(composerController!);
            composerController?.richTextWebController = mockRichTextWebController;

            composerController?.setTextEditorWeb(emailContent);
            composerController?.composerArguments.value = ComposerArguments();
            when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
            when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
              emailContent: anyNamed('emailContent'),
            )).thenAnswer((_) async => emailContent);
            when(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')))
              .thenAnswer((_) => Stream.value(
                Left(SaveEmailAsDraftsFailure(Exception()))));

            await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
              child: const Stack(children: [ComposerView()])));
            await tester.pump();
            composerController?.handleInitHtmlEditorWeb(emailContent);

            await tester.tap(find.byKey(const Key(UiKeys.closeComposerButton)));
            await tester.pumpAndSettle();

            final appLocalizations = AppLocalizations.of(
              tester.element(find.byType(ComposerView)));
            await tester.tap(find.text(appLocalizations.save));
            await tester.pump();
            await untilCalled(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')));
            await tester.pumpAndSettle();

            expect(find.text(appLocalizations.closeAnyway), findsOneWidget);
            expect(find.text(appLocalizations.edit), findsOneWidget);
            expect(find.byType(ComposerView), findsOneWidget);

            PlatformInfo.isTestingForWeb = false;
          });
        });

        testWidgets(
          'Should update _savedEmailDraftHash\n'
          'When user click save draft button\n'
          'And UpdateEmailDraftsSuccess is returned',
        (tester) async {
          await tester.runAsync(() async {
            // arrange
            PlatformInfo.isTestingForWeb = true;
            InAppWebViewPlatform.instance = MockWebViewPlatform();

            when(mockUploadController.uploadInlineViewState).thenReturn(
              Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(
              RxList<UploadFileState>());
            
            Get.put(composerController!);
            composerController?.richTextWebController = mockRichTextWebController;

            composerController?.onChangeTextEditorWeb(emailContent);
            composerController?.subjectEmail.value = emailSubject;
            composerController?.listToEmailAddress = [toRecipient];
            composerController?.listCcEmailAddress = [ccRecipient];
            composerController?.listBccEmailAddress = [bccRecipient];
            composerController?.listReplyToEmailAddress = [replyToRecipient];
            when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
            when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
              emailContent: anyNamed('emailContent'),
            )).thenAnswer((_) async => emailContent);

            final selectedIdentity = Identity(id: IdentityId(Id('alice')));
            composerController?.identitySelected.value = selectedIdentity;
            composerController?.composerArguments.value = ComposerArguments();
            when(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')))
              .thenAnswer((_) => Stream.value(
                Right(UpdateEmailDraftsSuccess(emailId: EmailId(Id('123')), attachments: [], htmlBodyAttachments: []))));

            final savedEmailDraft = SavedComposingEmail(
              content: emailContent,
              subject: emailSubject,
              toRecipients: {toRecipient},
              ccRecipients: {ccRecipient},
              bccRecipients: {bccRecipient},
              replyToRecipients: {replyToRecipient},
              identity: selectedIdentity,
              attachments: [attachment],
              hasReadReceipt: false,
              isMarkAsImportant: false,
            );

            await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
              child: const Stack(children: [ComposerView()])));
            await tester.pump();
            
            // act
            final saveAsDraftButton = find.ancestor(
              of: find.byType(InkWell),
              matching: find.byWidgetPredicate(
                (widget) => widget is TMailButtonWidget
                  && widget.icon == ImagePaths().icSaveToDraft));
            await tester.tap(saveAsDraftButton);
            await tester.pump();
            await untilCalled(
              mockCreateNewAndSaveEmailToDraftsInteractor.execute(
                createEmailRequest: anyNamed('createEmailRequest'),
                cancelToken: anyNamed('cancelToken')));
            // The dialog hands its result back after the interactor is called.
            await pumpEventQueue();
            
            // assert
            expect(
              composerController?.savedEmailDraftHash,
              equals(savedEmailDraft.asString().hashCode),
            );

            // tear down
            PlatformInfo.isTestingForWeb = false;
          });
        });
      });

      group('email action type is EmailActionType.editDraft:', () {
        test(
          'Should update _savedEmailDraftHash\n'
          'When screenDisplayMode is normal',
        () async {
          // arrange
          final composerArguments = ComposerArguments(
            emailActionType: EmailActionType.editDraft,
            displayMode: ScreenDisplayMode.normal,
            selectedIdentityId: identity.id,
          );
          composerController?.composerArguments.value = composerArguments;
          composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
          composerController?.subjectEmail.value = emailSubject;
          composerController?.listToEmailAddress = [toRecipient];
          composerController?.listCcEmailAddress = [ccRecipient];
          composerController?.listBccEmailAddress = [bccRecipient];
          composerController?.listReplyToEmailAddress = [replyToRecipient];
          composerController?.hasRequestReadReceipt.value = alwaysReadReceiptEnabled;
          composerController?.isMarkAsImportant.value = isMarkAsImportant;
          composerController?.screenDisplayMode.value = composerArguments.displayMode;
          composerController?.currentEmailActionType = composerArguments.emailActionType;
          composerController?.listFromIdentities.value = [identity];
          composerController?.identitySelected.value = null;

          when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
          when(mockHtmlEditorApi.getText()).thenAnswer((_) async => emailContent);
          when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) async => emailContent);

          final savedEmailDraft = SavedComposingEmail(
            content: emailContent,
            subject: emailSubject,
            toRecipients: {toRecipient},
            ccRecipients: {ccRecipient},
            bccRecipients: {bccRecipient},
            replyToRecipients: {replyToRecipient},
            identity: identity,
            attachments: [attachment],
            hasReadReceipt: alwaysReadReceiptEnabled,
            isMarkAsImportant: isMarkAsImportant,
          );

          // act
          composerController?.setupSelectedIdentity();

          await untilCalled(mockHtmlEditorApi.getText());
          await untilCalled(
              mockComposerRepository.removeCollapsedExpandedSignatureEffect(
                  emailContent: anyNamed('emailContent')));

          // assert
          expect(
            composerController?.savedEmailDraftHash,
            equals(savedEmailDraft.asString().hashCode),
          );
        });

        test(
          'Should update _savedEmailDraftHash\n'
          'When screenDisplayMode is minimize',
        () async {
          // arrange
          final composerArguments = ComposerArguments(
            emailActionType: EmailActionType.editDraft,
            displayMode: ScreenDisplayMode.minimize,
            selectedIdentityId: identity.id,
          );
          composerController?.composerArguments.value = composerArguments;
          composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
          composerController?.subjectEmail.value = emailSubject;
          composerController?.listToEmailAddress = [toRecipient];
          composerController?.listCcEmailAddress = [ccRecipient];
          composerController?.listBccEmailAddress = [bccRecipient];
          composerController?.listReplyToEmailAddress = [replyToRecipient];
          composerController?.hasRequestReadReceipt.value = alwaysReadReceiptEnabled;
          composerController?.isMarkAsImportant.value = isMarkAsImportant;
          composerController?.screenDisplayMode.value = composerArguments.displayMode;
          composerController?.currentEmailActionType = composerArguments.emailActionType;
          composerController?.listFromIdentities.value = [identity];
          composerController?.identitySelected.value = null;

          when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
          when(mockHtmlEditorApi.getText()).thenAnswer((_) async => emailContent);
          when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) async => emailContent);

          final savedEmailDraft = SavedComposingEmail(
            content: emailContent,
            subject: emailSubject,
            toRecipients: {toRecipient},
            ccRecipients: {ccRecipient},
            bccRecipients: {bccRecipient},
            replyToRecipients: {replyToRecipient},
            identity: identity,
            attachments: [attachment],
            hasReadReceipt: alwaysReadReceiptEnabled,
            isMarkAsImportant: isMarkAsImportant,
          );

          // act
          composerController?.setupSelectedIdentityWithoutApplySignature();

          await untilCalled(mockHtmlEditorApi.getText());
          await untilCalled(
              mockComposerRepository.removeCollapsedExpandedSignatureEffect(
                  emailContent: anyNamed('emailContent')));

          // assert
          expect(
            composerController?.savedEmailDraftHash,
            equals(savedEmailDraft.asString().hashCode),
          );
        });
      });

      for (final actionType in [
        EmailActionType.reply,
        EmailActionType.replyAll,
        EmailActionType.replyToList,
        EmailActionType.forward,
        EmailActionType.editAsNewEmail,
      ]) {
        group('email action type is $actionType:', () {
          test(
            'Should update _savedEmailDraftHash\n'
            'And not mark email as changed\n'
            'When composer setup completes without user modification',
          () async {
            // arrange
            final composerArguments = ComposerArguments(
              emailActionType: actionType,
              displayMode: ScreenDisplayMode.minimize,
              selectedIdentityId: identity.id,
            );
            composerController?.composerArguments.value = composerArguments;
            composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
            composerController?.subjectEmail.value = emailSubject;
            composerController?.listToEmailAddress = [toRecipient];
            composerController?.listCcEmailAddress = [ccRecipient];
            composerController?.listBccEmailAddress = [bccRecipient];
            composerController?.listReplyToEmailAddress = [replyToRecipient];
            composerController?.hasRequestReadReceipt.value = alwaysReadReceiptEnabled;
            composerController?.isMarkAsImportant.value = isMarkAsImportant;
            composerController?.screenDisplayMode.value = composerArguments.displayMode;
            composerController?.currentEmailActionType = composerArguments.emailActionType;
            composerController?.listFromIdentities.value = [identity];

            when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
            when(mockHtmlEditorApi.getText()).thenAnswer((_) async => emailContent);
            when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
            when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
              emailContent: anyNamed('emailContent'),
            )).thenAnswer((_) async => emailContent);

            final savedEmailDraft = SavedComposingEmail(
              content: emailContent,
              subject: emailSubject,
              toRecipients: {toRecipient},
              ccRecipients: {ccRecipient},
              bccRecipients: {bccRecipient},
              replyToRecipients: {replyToRecipient},
              identity: identity,
              attachments: [attachment],
              hasReadReceipt: alwaysReadReceiptEnabled,
              isMarkAsImportant: isMarkAsImportant,
            );

            // act
            await composerController?.setupSelectedIdentityWithoutApplySignature();
            await composerController?.initEmailDraftHash();

            // assert
            expect(
              composerController?.savedEmailDraftHash,
              equals(savedEmailDraft.asString().hashCode),
            );
            expect(composerController?.isEmailChanged.value, isFalse);
          });
        });
      }

      test(
        'Should update _savedEmailDraftHash on web\n'
        'When email action type is editAsNewEmail\n'
        'And identity is already selected from the email header',
      () async {
        // arrange
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);

        composerController?.composerArguments.value = ComposerArguments(
          emailActionType: EmailActionType.editAsNewEmail,
        );
        composerController?.currentEmailActionType = EmailActionType.editAsNewEmail;
        composerController?.identitySelected.value = identity;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.subjectEmail.value = emailSubject;

        when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => emailContent);

        final savedEmailDraft = SavedComposingEmail(
          content: emailContent,
          subject: emailSubject,
          toRecipients: {},
          ccRecipients: {},
          bccRecipients: {},
          replyToRecipients: {},
          identity: identity,
          attachments: [attachment],
          hasReadReceipt: false,
          isMarkAsImportant: false,
        );

        // act
        await composerController?.setupSelectedIdentity();
        await untilCalled(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        ));
        await Future.delayed(Duration.zero);

        // assert
        expect(
          composerController?.savedEmailDraftHash,
          equals(savedEmailDraft.asString().hashCode),
        );
        expect(composerController?.isEmailChanged.value, isFalse);
      });

      test(
        'Should update _savedEmailDraftHash on web\n'
        'When email action type is editDraft\n'
        'And identity is already selected from the draft header',
      () async {
        // arrange
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);

        composerController?.composerArguments.value = ComposerArguments(
          emailActionType: EmailActionType.editDraft,
        );
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.identitySelected.value = identity;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.subjectEmail.value = emailSubject;

        when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => emailContent);

        final savedEmailDraft = SavedComposingEmail(
          content: emailContent,
          subject: emailSubject,
          toRecipients: {},
          ccRecipients: {},
          bccRecipients: {},
          replyToRecipients: {},
          identity: identity,
          attachments: [attachment],
          hasReadReceipt: false,
          isMarkAsImportant: false,
        );

        // act
        await composerController?.setupSelectedIdentity();
        await Future.delayed(const Duration(milliseconds: 100));

        // assert
        expect(
          composerController?.savedEmailDraftHash,
          equals(savedEmailDraft.asString().hashCode),
        );
        expect(composerController?.isEmailChanged.value, isFalse);
      });

      for (final actionType in [
        EmailActionType.compose,
        EmailActionType.reply,
        EmailActionType.replyAll,
        EmailActionType.replyToList,
        EmailActionType.forward,
        EmailActionType.editAsNewEmail,
      ]) {
        test(
          'Should resynchronize _savedEmailDraftHash on web\n'
          'When email action type is $actionType\n'
          'And the signature is inserted after the initial hash',
        () async {
          // arrange
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);

          const contentWithSignature = '$emailContent'
              '<div class="tmail-signature" style="clear: both; display: block;">signature</div>';

          composerController?.composerArguments.value = ComposerArguments(
            emailActionType: actionType,
          );
          composerController?.currentEmailActionType = actionType;
          composerController?.identitySelected.value = identity;
          composerController?.setTextEditorWeb(emailContent);
          composerController?.subjectEmail.value = emailSubject;

          when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((invocation) async =>
              invocation.namedArguments[#emailContent] as String);

          await composerController?.initEmailDraftHash();

          final savedEmailDraft = SavedComposingEmail(
            content: contentWithSignature,
            subject: emailSubject,
            toRecipients: {},
            ccRecipients: {},
            bccRecipients: {},
            replyToRecipients: {},
            identity: identity,
            attachments: [attachment],
            hasReadReceipt: false,
            isMarkAsImportant: false,
          );

          // act
          composerController?.onChangeTextEditorWeb(contentWithSignature);
          await Future.delayed(Duration.zero);

          // assert
          expect(
            composerController?.savedEmailDraftHash,
            equals(savedEmailDraft.asString().hashCode),
          );
          expect(composerController?.isEmailChanged.value, isFalse);
        });
      }

      test(
        'Should not resynchronize _savedEmailDraftHash on web\n'
        'When the only signature is nested in quoted content',
      () async {
        // arrange
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);

        const contentWithQuotedSignature = '$emailContent'
            '<blockquote><div class="tmail-signature">quoted signature</div></blockquote>';

        composerController?.composerArguments.value = ComposerArguments(
          emailActionType: EmailActionType.reply,
        );
        composerController?.currentEmailActionType = EmailActionType.reply;
        composerController?.identitySelected.value = identity;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.subjectEmail.value = emailSubject;

        when(mockUploadController.attachmentsUploaded).thenReturn([attachment]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((invocation) async =>
            invocation.namedArguments[#emailContent] as String);

        await composerController?.initEmailDraftHash();
        final initialDraftHash = composerController?.savedEmailDraftHash;

        // act
        composerController?.onChangeTextEditorWeb(contentWithQuotedSignature);
        await Future.delayed(Duration.zero);

        // assert
        expect(composerController?.savedEmailDraftHash, equals(initialDraftHash));
        expect(composerController?.synchronizeInitDraftHash, isFalse);
      });

      test(
        'Should not restore the signature\n'
        'When the loaded content already contains a top-level signature',
      () async {
        // arrange
        const contentWithExpandedSignature = '$emailContent'
            '<div class="tmail-signature">signature</div>';

        // act
        await composerController?.restoreCollapsibleSignatureButton(
          contentWithExpandedSignature,
        );

        // assert
        expect(composerController?.restoringSignatureButton, isFalse);
        expect(composerController?.synchronizeInitDraftHash, isFalse);
      });

      test(
        'Should clear restoringSignatureButton\n'
        'When the restored nested signature is not inserted',
      () async {
        // arrange
        const contentWithQuotedSignature = '$emailContent'
            '<blockquote><div class="tmail-signature">quoted signature</div></blockquote>';
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Left(TransformHtmlEmailContentFailure(Exception()))));

        // act
        await composerController?.restoreCollapsibleSignatureButton(
          contentWithQuotedSignature,
        );

        // assert
        expect(composerController?.restoringSignatureButton, isFalse);
      });
    });

    group('selectIdentity signature removal test:', () {
      final formerIdentity = Identity(id: IdentityId(Id('former')), name: 'Former');
      final nextIdentity = Identity(id: IdentityId(Id('next')), name: 'Next');

      setUp(() {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.richTextWebController = mockRichTextWebController;
        reset(mockRichTextWebController.editorController);
        reset(mockHtmlEditorApi);
      });

      test(
        'Should remove every signature through the tmail script\n'
        'When switching from a former identity',
      () async {
        composerController?.identitySelected.value = formerIdentity;

        await composerController?.selectIdentity(nextIdentity);

        verify(mockRichTextWebController.editorController
            .evaluateJavascriptWeb(HtmlUtils.removeAllSignatures.name)).called(1);
        verifyNever(mockRichTextWebController.editorController.removeSignature());
        verifyNever(mockRichTextWebController.editorController.getText());
      });

      test(
        'Should not remove any signature\n'
        'When there is no former identity',
      () async {
        composerController?.identitySelected.value = null;

        await composerController?.selectIdentity(nextIdentity);

        verifyNever(mockRichTextWebController.editorController
            .evaluateJavascriptWeb(HtmlUtils.removeAllSignatures.name));
      });

      test(
        'Should remove every signature through the tmail script on mobile\n'
        'When switching from a former identity',
      () async {
        PlatformInfo.isTestingForWeb = false;
        final mockWebViewController = MockInAppWebViewController();
        composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
        when(mockHtmlEditorApi.webViewController).thenReturn(mockWebViewController);
        composerController?.identitySelected.value = formerIdentity;

        await composerController?.selectIdentity(nextIdentity);

        verify(mockWebViewController.evaluateJavascript(
          source: HtmlUtils.removeAllSignatures.script,
        )).called(1);
        verifyNever(mockHtmlEditorApi.removeSignature());
      });
    });

    group('readContentInEditor on mobile test:', () {
      test(
        'Should throw\n'
        'When the mobile editor is not attached',
      () async {
        composerController?.richTextMobileTabletController = null;

        await expectLater(composerController!.readContentInEditor(), throwsStateError);
      });

      test(
        'Should return an empty body\n'
        'When the attached mobile editor holds none',
      () async {
        composerController?.richTextMobileTabletController = mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
        when(mockHtmlEditorApi.getText()).thenAnswer((_) async => '');

        expect(await composerController!.readContentInEditor(), '');
      });
    });

    group('applySignature test:', () {
      const rawSignature = '<p style="line-height:0.1;">Alice</p>';

      void useMobileEditor() {
        composerController?.richTextMobileTabletController =
            mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);
      }

      void verifyNoMobileSignatureInserted() => verifyNever(mockHtmlEditorApi
          .insertSignature(any, allowCollapsed: anyNamed('allowCollapsed')));

      test(
        'Should insert the normalized signature into the editor\n'
        'When TransformHtmlEmailContentInteractor succeeds',
      () async {
        const transformedDocument =
            '<html><head></head><body><p>Alice</p></body></html>';
        const normalizedSignature = '<p>Alice</p>';
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentSuccess(transformedDocument))));

        await composerController?.applySignature(rawSignature);

        final captured = verify(mockTransformHtmlEmailContentInteractor
                .execute(rawSignature, captureAny))
            .captured;
        final configuration = captured.single as TransformConfiguration;
        expect(
          configuration.domTransformers.single,
          isA<NormalizeLineHeightInStyleTransformer>(),
        );
        verify(mockHtmlEditorApi.insertSignature(
          normalizedSignature,
          allowCollapsed: false,
        )).called(1);
      });

      test(
        'Should keep the signature stylesheet when inserting into the editor\n'
        'When the transformed document carries a <style> block in <head>',
      () async {
        // A signature whose first node is a <style> block parses with that
        // block hoisted into <head> — this is the exact document the
        // forComposerSignature() pipeline returns for such a signature.
        const transformedDocument =
            '<html><head><style>.sig{color:#093}</style></head>'
            '<body><p class="sig">Alice</p></body></html>';
        const normalizedSignature =
            '<style>.sig{color:#093}</style><p class="sig">Alice</p>';
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentSuccess(transformedDocument))));

        await composerController?.applySignature(rawSignature);

        verify(mockHtmlEditorApi.insertSignature(
          normalizedSignature,
          allowCollapsed: false,
        )).called(1);
      });

      test(
        'Should insert the normalized signature fragment into the web editor\n'
        'When TransformHtmlEmailContentInteractor succeeds',
      () async {
        const transformedDocument =
            '<html><head></head><body><p>Alice</p></body></html>';
        const normalizedSignature = '<p>Alice</p>';
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.richTextWebController = mockRichTextWebController;
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentSuccess(transformedDocument))));

        await composerController?.applySignature(rawSignature);

        verify(mockRichTextWebController.editorController.insertSignature(
          normalizedSignature,
          allowCollapsed: false,
        )).called(1);
      });

      test(
        'Should not insert the signature into the editor\n'
        'When TransformHtmlEmailContentInteractor fails',
      () async {
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Left(TransformHtmlEmailContentFailure(Exception()))));

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
      });

      test(
        'Should not insert the signature into the editor\n'
        'When TransformHtmlEmailContentInteractor throws a stream error',
      () async {
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.error(Exception('transform crashed')));

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
      });

      test(
        'Should not insert the signature into the editor\n'
        'When TransformHtmlEmailContentInteractor returns an empty stream',
      () async {
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => const Stream.empty());

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
      });

      test(
        'Should not insert the signature into the editor\n'
        'When the sanitized signature is blank (only active content)',
      () async {
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentSuccess('   '))));

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
      });

      test(
        'Should not insert the signature into the editor\n'
        'When the last emitted state is not TransformHtmlEmailContentSuccess',
      () async {
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentLoading())));

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
      });

      test(
        'Should not insert the signature into the web editor\n'
        'When the sanitized signature is blank (only active content)',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.richTextWebController = mockRichTextWebController;
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(Right(TransformHtmlEmailContentSuccess(
                '<html><head></head><body></body></html>'))));

        await composerController?.applySignature(
          '<iframe src="javascript:alert(1)"></iframe>',
        );

        final editor =
            mockRichTextWebController.editorController as MockHtmlEditorController;
        verifyNever(editor.insertSignature(
          any,
          allowCollapsed: anyNamed('allowCollapsed'),
        ));
      });

      test(
        'Should log an error forced to the web console\n'
        'When no signature is inserted because sanitizing left it blank',
      () async {
        final logHandler = CapturingLogHandler();
        AppLoggerRegistry.instance.registerHandler(logHandler);
        addTearDown(AppLoggerRegistry.instance.resetForTesting);
        useMobileEditor();
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(
                Right(TransformHtmlEmailContentSuccess('   '))));

        await composerController?.applySignature(rawSignature);

        verifyNoMobileSignatureInserted();
        expect(logHandler.errorRecords, isNotEmpty);
        expect(logHandler.errorRecords.single.webConsoleEnabled, isTrue);
      });
    });

    group('handleSendMessageResult test:', () {
      Future<BuildContext> pumpContext(WidgetTester tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
          child: Builder(builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          }),
        ));
        await tester.pump();
        return capturedContext;
      }

      testWidgets(
        'Should mark and toast the rejected addresses\n'
        'When sending fails with InvalidRecipientsException',
      (tester) async {
        final context = await pumpContext(tester);
        composerController?.invalidRecipients.value = {'stale@linagora.com'};

        await composerController?.handleSendMessageResult(
          context: context,
          resultState: SendEmailFailure(
            exception: InvalidRecipientsException(
              {},
              {'Bad@Linagora.com'},
              createdEmailId: EmailId(Id('email-1')),
            ),
          ),
        );

        expect(composerController?.invalidRecipients.value, {'bad@linagora.com'});
        verify(mockAppToast.showToastErrorMessage(
          any,
          argThat(contains('Bad@Linagora.com')),
        )).called(1);
        verify(mockMailboxDashBoardController
            .deleteEmailPermanentlyInBackground(EmailId(Id('email-1'))))
            .called(1);
      });

      testWidgets(
        'Should keep the composer open, delete the refused email and show the domain dialog\n'
        'When the server refuses the submission with ForbiddenToSendException',
      (tester) async {
        final context = await pumpContext(tester);
        composerController?.invalidRecipients.value = {'stale@linagora.com'};

        var handled = false;
        composerController
            ?.handleSendMessageResult(
              context: context,
              resultState: SendEmailFailure(
                exception: ForbiddenToSendException(
                  createdEmailId: EmailId(Id('email-1')),
                ),
              ),
            )
            .then((_) => handled = true);
        await tester.pumpAndSettle();

        expect(find.byType(DomainActivationPendingDialog), findsOneWidget);
        expect(composerController?.invalidRecipients.value, isEmpty);
        verify(mockMailboxDashBoardController
            .deleteEmailPermanentlyInBackground(EmailId(Id('email-1'))))
            .called(1);
        verifyNever(mockAppToast.showToastErrorMessage(any, any));
        // The generic failure dialog offers "Close anyway", which drops the email.
        expect(find.text('Close anyway'), findsNothing);

        await tester.tap(find.byKey(LinagoraDialog.primaryActionKey));
        await tester.pumpAndSettle();

        expect(find.byType(DomainActivationPendingDialog), findsNothing);
        expect(handled, isTrue);
      });

      testWidgets(
        'Should show the domain dialog without deleting any email\n'
        'When the pre-send check refuses with ForbiddenToSendException',
      (tester) async {
        final context = await pumpContext(tester);

        composerController?.handleSendMessageResult(
          context: context,
          resultState: SendEmailFailure(exception: ForbiddenToSendException()),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DomainActivationPendingDialog), findsOneWidget);
        verify(mockMailboxDashBoardController
            .deleteEmailPermanentlyInBackground(null))
            .called(1);

        await tester.tap(find.byKey(LinagoraDialog.closeButtonKey));
        await tester.pumpAndSettle();
        expect(find.byType(DomainActivationPendingDialog), findsNothing);
      });

      testWidgets(
        'Should clear the invalid marks\n'
        'When sending fails with an exception other than InvalidRecipientsException',
      (tester) async {
        final context = await pumpContext(tester);
        // Unmounted context skips the generic confirm dialog.
        await tester.pumpWidget(const SizedBox.shrink());
        composerController?.invalidRecipients.value = {'bad@linagora.com'};

        await composerController?.handleSendMessageResult(
          context: context,
          resultState: SendEmailFailure(exception: SetMethodException({})),
        );

        expect(composerController?.invalidRecipients.value, isEmpty);
      });
    });

    group('insertHtmlIntoEditor on mobile:', () {
      const cardHtml = '<div class="file-card">a.zip</div>';

      // The rich text mock is shared by the whole file: start and end each test clean.
      setUp(() => reset(mockRichTextMobileTabletController));
      tearDown(() => reset(mockRichTextMobileTabletController));

      test(
        'Should return false and insert nothing\n'
        'When no mobile editor is attached',
      () async {
        composerController?.richTextMobileTabletController =
            mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(null);

        final inserted = await composerController?.insertHtmlIntoEditor(cardHtml);

        expect(inserted, isFalse);
        verifyNever(mockRichTextMobileTabletController.restoreMobileEditorFocus());
      });

      testWidgets(
        'Should restore the editor focus, insert the html once and return true\n'
        'When a mobile editor is attached',
      (tester) async {
        composerController?.richTextMobileTabletController =
            mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);
        final calls = <String>[];
        when(mockRichTextMobileTabletController.restoreMobileEditorFocus())
            .thenAnswer((_) async => calls.add('restoreFocus'));
        when(mockHtmlEditorApi.insertHtml(any))
            .thenAnswer((invocation) async => calls.add('insertHtml:${invocation.positionalArguments.single}'));

        bool? inserted;
        composerController!.insertHtmlIntoEditor(cardHtml).then((value) => inserted = value);
        // The insert completes at the end of a frame scheduled after the mocks resolve.
        for (var frame = 0; frame < 5 && inserted == null; frame++) {
          await tester.pump();
        }

        expect(inserted, isTrue);
        expect(calls, ['restoreFocus', 'insertHtml:$cardHtml']);
      });
    });

    group('insertHtmlIntoEditor on web:', () {
      const cardHtml = '<div class="file-card">a.zip</div>';

      setUp(() {
        PlatformInfo.isTestingForWeb = true;
        // The web editor mock is shared by the whole file: start each test clean.
        reset(mockRichTextWebController.editorController);
      });
      tearDown(() => PlatformInfo.isTestingForWeb = false);

      test(
        'Should return false\n'
        'When no web editor is attached',
      () async {
        composerController?.richTextWebController = null;

        final inserted = await composerController?.insertHtmlIntoEditor(cardHtml);

        expect(inserted, isFalse);
      });

      testWidgets(
        'Should insert the html once and return true\n'
        'When a web editor is attached',
      (tester) async {
        composerController?.richTextWebController = mockRichTextWebController;

        bool? inserted;
        composerController!.insertHtmlIntoEditor(cardHtml).then((value) => inserted = value);
        // The insert completes at the end of the next frame.
        for (var frame = 0; frame < 5 && inserted == null; frame++) {
          await tester.pump();
        }

        expect(inserted, isTrue);
        verify(mockRichTextWebController.editorController.insertHtml(cardHtml)).called(1);
      });
    });

    group('code view on web:', () {
      setUp(() {
        reset(mockRichTextWebController.editorController);
        composerController?.richTextWebController = mockRichTextWebController;
      });

      tearDown(() {
        mockRichTextWebController.isCodeViewBusyForTest = false;
        mockRichTextWebController.isCodeViewOnForTest = false;
      });

      test(
        'Should sanitize the body it hands out\n'
        'When the editor changed it while code view is on',
      () {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        mockRichTextWebController.isCodeViewOnForTest = true;

        composerController?.onChangeTextEditorWeb('<img src="x" onerror="alert(1)"><p>text</p>');

        expect(composerController?.textEditorWeb, isNot(contains('onerror')));
      });

      test(
        'Should not read and write back the editor HTML\n'
        'When code view is on or being left',
      () async {
        mockRichTextWebController.isCodeViewBusyForTest = true;

        composerController?.displayScreenTypeComposerAction(ScreenDisplayMode.fullScreen);
        await Future<void>.delayed(Duration.zero);

        verifyNever(mockRichTextWebController.editorController.getText());
        expect(composerController?.screenDisplayMode.value, ScreenDisplayMode.fullScreen);
      });

      test(
        'Should write the editor HTML back before switching\n'
        'When code view is off',
      () async {
        when(mockRichTextWebController.editorController.getText())
            .thenAnswer((_) async => '<p>body</p>');

        composerController?.displayScreenTypeComposerAction(ScreenDisplayMode.fullScreen);
        await untilCalled(mockRichTextWebController.editorController.setText('<p>body</p>'));

        verify(mockRichTextWebController.editorController.setText('<p>body</p>')).called(1);
      });

      test(
        'Should not write the editor HTML back\n'
        'When code view becomes busy during getText',
      () async {
        final html = Completer<String>();
        when(mockRichTextWebController.editorController.getText())
            .thenAnswer((_) => html.future);

        composerController?.displayScreenTypeComposerAction(ScreenDisplayMode.fullScreen);
        await untilCalled(mockRichTextWebController.editorController.getText());
        mockRichTextWebController.isCodeViewBusyForTest = true;
        const rawHtml = '<img src=x onerror="alert(1)">';
        html.complete(rawHtml);
        await Future<void>.delayed(Duration.zero);

        verifyNever(mockRichTextWebController.editorController.setText(rawHtml));
        expect(composerController?.screenDisplayMode.value, ScreenDisplayMode.fullScreen);
      });
    });

    group('oversize files and the Drive recovery:', () {
      testWidgets(
        'Should hand the files to the Drive recovery and not upload them\n'
        'When they exceed the server limit and Drive is enabled',
      (tester) async {
        when(mockMailboxDashBoardController.maxSizeAttachmentsPerEmail)
            .thenReturn(UnsignedInt(100));
        // The dashboard mock is shared by the whole file: drop the limit after the test.
        addTearDown(() => when(mockMailboxDashBoardController.maxSizeAttachmentsPerEmail)
            .thenReturn(null));
        final container = _buildDriveRecoveryContainer();
        addTearDown(container.dispose);
        final startedBatches = _recordStartedDriveBatches(container);
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
          providerContainer: container,
          child: const SizedBox.shrink(),
        ));
        // Lets the localizations load: the recovery's dialog reads them.
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(SizedBox));
        var allowed = false;

        unawaited(composerController!.attachmentUploadValidationService.validateFiles(
          context: context,
          files: [
            FileBytesInfo(fileName: 'big.zip', fileSize: 200, bytes: Uint8List(200)),
          ],
          onAllowed: () => allowed = true,
        ));
        await tester.pumpAndSettle();

        expect(startedBatches, [['big.zip']]);
        expect(allowed, isFalse);
      });
    });

    group('markCleanClose - platform guard:', () {
      test(
          'Should set isCleanClose flag in the notifier\n'
          'When on Android with valid autoSaveComposerId', () {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          appProviderContainer
              .invalidate(composerAutoSaveProvider('mark-cc-android-test'));
        });

        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'mark-cc-android-test',
        );

        // act
        ctrl.markCleanClose();

        // assert
        expect(
          appProviderContainer
              .read(composerAutoSaveProvider('mark-cc-android-test').notifier)
              .isCleanClose,
          isTrue,
        );
      });

      test(
          'Should be a no-op\n'
          'When platform is not Android even with valid autoSaveComposerId',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          appProviderContainer
              .invalidate(composerAutoSaveProvider('mark-cc-noop-test'));
        });

        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'mark-cc-noop-test',
        );

        // act
        ctrl.markCleanClose();

        // assert — notifier should remain at default (isCleanClose: false)
        expect(
          appProviderContainer
              .read(composerAutoSaveProvider('mark-cc-noop-test').notifier)
              .isCleanClose,
          isFalse,
        );
      });
      // composerController has composerId = null in this test setup.
      // _autoSaveNotifier() returns null for null composerId, so no provider
      // entry is created regardless of platform. These tests verify that
      // markCleanClose() does not throw and behaves safely on all platforms.

      test(
        'Should not throw on web\n'
        'When composerId is null',
      () {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);

        expect(
          () => composerController?.markCleanClose(),
          returnsNormally,
        );
      });

      test(
        'Should not throw on non-web\n'
        'When composerId is null',
      () {
        PlatformInfo.isTestingForWeb = false;

        expect(
          () => composerController?.markCleanClose(),
          returnsNormally,
        );
      });
    });

    // Runs when the app is forced to log out (e.g. rejected OIDC refresh) with
    // a composer open: web saves the draft to cache before the redirect.
    group('capabilities of the shown account:', () {
      void showBob(Session session) {
        mockMailboxDashBoardController.currentSession = session;
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        addTearDown(() {
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountIdOverride = null;
          mockMailboxDashBoardController.scribeEndpointAccountIds = {};
        });
      }

      test('SHOULD NOT offer AI Scribe while the shown account has no Scribe endpoint, even though mine has', () {
        showBob(DelegationFixtures.session());
        mockMailboxDashBoardController.scribeEndpointAccountIds = {AccountFixtures.aliceAccountId};

        expect(composerController!.isAIScribeAvailable, isFalse);
      });

      test('offers AI Scribe while both my own and the shown account have a Scribe endpoint', () {
        showBob(DelegationFixtures.session());
        mockMailboxDashBoardController.scribeEndpointAccountIds = {
          AccountFixtures.aliceAccountId,
          DelegationFixtures.bobAccountId,
        };

        expect(composerController!.isAIScribeAvailable, isTrue);
      });

      group('getAutoCompleteSuggestion:', () {
        late MockGetAutoCompleteInteractor getAutoCompleteInteractor;

        setUp(() {
          getAutoCompleteInteractor = MockGetAutoCompleteInteractor();
          Get.put<GetAutoCompleteInteractor>(getAutoCompleteInteractor);
          when(getAutoCompleteInteractor.execute(any))
              .thenAnswer((_) async => Right(GetAutoCompleteSuccess([])));
        });

        test('SHOULD NOT query contacts while the shown account has no contact autocomplete, even though mine has', () async {
          showBob(DelegationFixtures.sessionWithBobCapabilities(
            {CapabilityIdentifier.jmapMail},
            myExtraCapabilities: {tmailContactCapabilityIdentifier},
          ));

          await composerController!.getAutoCompleteSuggestion('car');

          verifyNever(getAutoCompleteInteractor.execute(any));
        });

        test('queries the contacts of the shown account, not of my own', () async {
          showBob(DelegationFixtures.sessionWithBobCapabilities(
            {CapabilityIdentifier.jmapMail, tmailContactCapabilityIdentifier},
          ));

          await composerController!.getAutoCompleteSuggestion('car');

          final pattern = verify(getAutoCompleteInteractor.execute(captureAny)).captured.single as AutoCompletePattern;
          expect(pattern.accountId, DelegationFixtures.bobAccountId);
        });
      });
    });

    // The composer restore of my own draft can open it after a notification tap switched to a
    // delegated mailbox: the draft keeps my identity id, and openComposer adds the identities of the
    // shown mailbox. Web editor mocks are used, the identity and account logic is shared by mobile.
    group('a draft of mine restored while a delegated mailbox is shown:', () {
      const draftContent = '<p>my draft</p>';
      final myIdentity = Identity(id: IdentityId(Id('my-identity')), name: 'Alice', email: 'alice@domain.tld');
      final bobIdentity = Identity(id: IdentityId(Id('bob-identity')), name: 'Bob', email: DelegationFixtures.bobAddress);

      setUp(() {
        PlatformInfo.isTestingForWeb = true;
        mockMailboxDashBoardController.currentSession = DelegationFixtures.session();
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        addTearDown(() {
          PlatformInfo.isTestingForWeb = false;
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountIdOverride = null;
        });
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(draftContent);
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.restoreComposerFromPersistentCache,
          selectedIdentityId: myIdentity.id,
          accountId: AccountFixtures.aliceAccountId,
        );
        composerController?.composerArguments.value = arguments;
        composerController?.currentEmailActionType = arguments.emailActionType;
        composerController?.listFromIdentities.value = [bobIdentity];
        composerController?.identitySelected.value = null;
      });

      test('control: keeps my identity when the identities list it', () async {
        composerController?.listFromIdentities.value = [bobIdentity, myIdentity];

        await composerController?.setupSelectedIdentity();

        expect(composerController?.identitySelected.value, myIdentity);
      });

      test('SHOULD NOT send my draft as the owner of the delegated mailbox', () async {
        await composerController?.setupSelectedIdentity();

        expect(composerController?.identitySelected.value, isNot(bobIdentity),
            reason: 'my identity is not listed, so the first identity of the shown mailbox is taken');
      });

      test('takes the first identity of my account WHEN the identity of my draft was deleted', () async {
        final myOtherIdentity = Identity(
          id: IdentityId(Id('my-other-identity')),
          name: 'Alice',
          email: 'alice.other@domain.tld',
          mayDelete: true,
        );
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([myOtherIdentity], null))),
        );
        await composerController?.setupListIdentities();

        await composerController?.setupSelectedIdentity();

        expect(composerController?.identitySelected.value, myOtherIdentity);
      });

      test('SHOULD NOT take an identity WHEN the identities of my account failed to load', () async {
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Left(GetAllIdentitiesFailure(Exception('offline')))),
        );
        await composerController?.setupListIdentities();

        await composerController?.setupSelectedIdentity();

        expect(composerController?.identitySelected.value, isNull);
      });

      test('SHOULD NOT save my draft into the delegated mailbox', () async {
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => draftContent);

        final request = await composerController?.buildCreateEmailRequestForAutoSave();

        expect(request?.accountId, AccountFixtures.aliceAccountId,
            reason: 'the auto-save and the send use the shown account');
      });

      test('offers the identities of my account, not those of the shown mailbox', () async {
        final myEditableIdentity = Identity(
          id: myIdentity.id,
          name: myIdentity.name,
          email: myIdentity.email,
          mayDelete: true,
        );
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([myEditableIdentity], null))),
        );

        await composerController?.setupListIdentities();

        expect(composerController?.listFromIdentities, [myEditableIdentity]);
      });

      test('SHOULD NOT reload the identities WHEN the draft belongs to the shown mailbox', () async {
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride = ShownAccountCapabilities.of(
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
        addTearDown(() => mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(null));
        await cacheIdentitiesOf(DelegationFixtures.bobAccountId, [bobIdentity]);
        final arguments = composerController!.composerArguments.value!.copyWith(
          accountId: DelegationFixtures.bobAccountId,
        );
        composerController?.composerArguments.value = arguments;
        composerController?.listFromIdentities.value = [];

        await composerController?.setupListIdentities();

        expect(composerController?.listFromIdentities, [bobIdentity]);
        verifyNever(mockGetAllIdentitiesInteractor.execute(any, any));
      });

      test('SHOULD NOT offer the server default identities of my account while a delegated mailbox is shown', () async {
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride = ShownAccountCapabilities.of(
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
        addTearDown(() => mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(null));
        composerController?.listFromIdentities.value = [];
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([myIdentity], null))),
        );

        await composerController?.setupListIdentities();

        expect(composerController?.listFromIdentities, isEmpty);
      });

      test('offers the server default identities of a delegated draft while my account is shown', () async {
        mockMailboxDashBoardController.shownAccountIdOverride = null;
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride = ShownAccountCapabilities.of(
          ActiveAccount.personal(DelegationFixtures.session()),
        );
        addTearDown(() => mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(null));
        final arguments = composerController!.composerArguments.value!.copyWith(
          accountId: DelegationFixtures.bobAccountId,
        );
        composerController?.composerArguments.value = arguments;
        composerController?.listFromIdentities.value = [];
        when(mockGetAllIdentitiesInteractor.execute(any, DelegationFixtures.bobAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([bobIdentity], null))),
        );

        await composerController?.setupListIdentities();

        expect(composerController?.listFromIdentities, [bobIdentity]);
      });
    });

    group('identities of a draft of the shown mailbox:', () {
      final serverDefaultIdentity = Identity(
        id: IdentityId(Id('server-default-identity')),
        name: 'Alice',
        email: 'alice@domain.tld',
        mayDelete: false,
      );
      final editableIdentity = Identity(
        id: IdentityId(Id('editable-identity')),
        name: 'Alice',
        email: 'alice.alias@domain.tld',
        mayDelete: true,
      );
      final arguments = ComposerArguments(
        emailActionType: EmailActionType.compose,
        accountId: AccountFixtures.aliceAccountId,
      );

      void showBobMailbox() {
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride = ShownAccountCapabilities.of(
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
        addTearDown(() {
          mockMailboxDashBoardController.shownAccountIdOverride = null;
          mockMailboxDashBoardController.shownAccountCapabilitiesOverride = ShownAccountCapabilities.of(null);
        });
      }

      setUp(() {
        mockMailboxDashBoardController.currentSession = DelegationFixtures.session();
        addTearDown(() => mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession);
        composerController?.composerArguments.value = arguments;
        composerController?.listFromIdentities.value = [];
      });

      test('SHOULD NOT load the identities again WHEN the cache holds only server default identities', () async {
        await cacheIdentitiesOf(AccountFixtures.aliceAccountId, [serverDefaultIdentity]);

        await composerController?.setupListIdentities();

        verifyNever(mockGetAllIdentitiesInteractor.execute(any, any));
        expect(composerController?.listFromIdentities, isEmpty);
      });

      test('loads the identities WHEN they are not cached yet', () async {
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([editableIdentity], null))),
        );

        await composerController?.setupListIdentities();

        verify(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).called(1);
        expect(composerController?.listFromIdentities, [editableIdentity]);
      });

      test('loads the identities once for composers opened while they load', () async {
        final answer = StreamController<Either<Failure, Success>>();
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId))
            .thenAnswer((_) => answer.stream);
        final secondComposer = createComposerController()..composerArguments.value = arguments;

        final loads = Future.wait([
          composerController!.setupListIdentities(),
          secondComposer.setupListIdentities(),
        ]);
        await pumpEventQueue();
        answer.add(Right(GetAllIdentitiesSuccess([editableIdentity], null)));
        await answer.close();
        await loads;

        verify(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).called(1);
        expect(composerController?.listFromIdentities, [editableIdentity]);
        expect(secondComposer.listFromIdentities, [editableIdentity]);
      });

      test('selects the default identity WHEN the editor loads before the identities', () async {
        final answer = StreamController<Either<Failure, Success>>();
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId))
            .thenAnswer((_) => answer.stream);
        Get.routing.args = arguments;
        addTearDown(() => Get.routing.args = null);

        final setup = composerController!.setupComposer();
        await pumpEventQueue();
        final editorLoaded = composerController!.onLoadCompletedMobileEditorAction(mockHtmlEditorApi, null);
        await pumpEventQueue();
        answer.add(Right(GetAllIdentitiesSuccess([editableIdentity], null)));
        await answer.close();
        await Future.wait([setup, editorLoaded]);

        expect(composerController?.identitySelected.value, editableIdentity);
      });

      test('offers only the editable identities WHEN the cache holds server defaults among them', () async {
        await cacheIdentitiesOf(AccountFixtures.aliceAccountId, [serverDefaultIdentity, editableIdentity]);

        await composerController?.setupListIdentities();

        verifyNever(mockGetAllIdentitiesInteractor.execute(any, any));
        expect(composerController?.listFromIdentities, [editableIdentity],
            reason: 'my own From picker never offers a server default identity');
      });

      test('loads the identities of the draft account WHEN another mailbox is shown, even with its identities cached', () async {
        final shownMailboxIdentity = Identity(
          id: IdentityId(Id('shown-mailbox-identity')),
          name: 'Bob',
          email: DelegationFixtures.bobAddress,
          mayDelete: false,
        );
        showBobMailbox();
        await cacheIdentitiesOf(DelegationFixtures.bobAccountId, [shownMailboxIdentity]);
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([editableIdentity], null))),
        );

        await composerController?.setupListIdentities();

        verify(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).called(1);
        expect(composerController?.listFromIdentities, [editableIdentity],
            reason: 'the cache of the shown mailbox does not hold the identities of my draft');
      });

      test('keeps the cached identities WHEN the composer clears its own', () async {
        final bobServerDefault = Identity(
          id: IdentityId(Id('bob-server-default')),
          name: 'Bob',
          email: DelegationFixtures.bobAddress,
          mayDelete: false,
        );
        showBobMailbox();
        await cacheIdentitiesOf(DelegationFixtures.bobAccountId, [bobServerDefault]);
        composerController?.composerArguments.value = arguments.copyWith(accountId: DelegationFixtures.bobAccountId);

        await composerController?.setupListIdentities();
        expect(composerController?.listFromIdentities, [bobServerDefault]);
        composerController?.listFromIdentities.clear();

        verifyNever(mockGetAllIdentitiesInteractor.execute(any, any));
        expect(Get.find<AccountIdentitiesSource>().cachedOf(DelegationFixtures.bobAccountId), [bobServerDefault],
            reason: 'a closed composer must not empty the list the next email or composer reuses');
      });

      test('SHOULD NOT change the offered identities WHEN they fail to load', () async {
        composerController?.listFromIdentities.value = [editableIdentity];
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Left(GetAllIdentitiesFailure(Exception('offline')))),
        );

        await composerController?.setupListIdentities();

        expect(composerController?.listFromIdentities, [editableIdentity]);
      });
    });

    group('onBeforeReconnect:', () {
      const emailContent = '<p>unsent draft</p>';

      test(
        'Should save the composer cache\n'
        'When platform is web and account and session are available',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.composerArguments.value = ComposerArguments();
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => emailContent);
        when(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).thenAnswer((_) async => Right(UIState.idle));

        await composerController?.onBeforeReconnect();

        final request = verify(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).captured.single as CreateEmailRequest;
        expect(request.emailContent, emailContent);
        expect(request.accountId, AccountFixtures.aliceAccountId);
      });

      test(
        'Should save the latest draft hash instead of the stale route one\n'
        'When the draft hash changed after the composer opened',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.composerArguments.value =
            ComposerArguments(savedDraftHash: 123);
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => emailContent);
        when(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).thenAnswer((_) async => Right(UIState.idle));
        await composerController?.initEmailDraftHash();
        final latestHash = composerController?.savedEmailDraftHash;
        expect(latestHash, isNot(123));

        await composerController?.onBeforeReconnect();

        final request = verify(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).captured.single as CreateEmailRequest;
        expect(request.savedDraftHash, latestHash);
      });

      test(
        'Should do nothing\n'
        'When platform is not web',
      () async {
        PlatformInfo.isTestingForWeb = false;
        composerController?.composerArguments.value = ComposerArguments();

        await composerController?.onBeforeReconnect();

        verifyNever(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        ));
      });

      // The account/session guard runs on web too. If either is already gone
      // when the forced logout starts, the draft is not written — logout still
      // proceeds, so the draft is lost. Locked here so the skip stays a
      // deliberate choice rather than a silent regression.
      test(
        'Should skip the save without throwing\n'
        'When platform is web but the account is already gone',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        mockMailboxDashBoardController.currentAccountId = null;
        addTearDown(() => mockMailboxDashBoardController.currentAccountId =
            AccountFixtures.aliceAccountId);
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.composerArguments.value = ComposerArguments();

        await composerController?.onBeforeReconnect();

        verifyNever(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        ));
      });

      test(
        'Should skip the save without throwing\n'
        'When platform is web but the session is already gone',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        mockMailboxDashBoardController.currentSession = null;
        addTearDown(() => mockMailboxDashBoardController.currentSession =
            SessionFixtures.aliceSession);
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.composerArguments.value = ComposerArguments();

        await composerController?.onBeforeReconnect();

        verifyNever(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        ));
      });
    });

    group('browser reload listeners:', () {
      String cacheKeyFor(String composerId) => TupleKey(
            EmailActionType.reopenComposerBrowser.name,
            AccountFixtures.aliceAccountId.asString,
            SessionFixtures.aliceSession.username.value,
            composerId,
          ).toString();

      ComposerSessionCacheDatasourceImpl createSessionDatasource(
        String composerId,
      ) {
        final datasource = ComposerSessionCacheDatasourceImpl(
          mockCacheExceptionThrower,
        );
        addTearDown(() async => datasource.removeComposerCacheById(
              AccountFixtures.aliceAccountId,
              SessionFixtures.aliceSession.username,
              composerId,
            ));
        return datasource;
      }

      void registerReloadHandler(
        ComposerController controller,
        ComposerSessionCacheDatasourceImpl datasource,
      ) {
        controller.registerReloadCacheAction(
          WebComposerReloadCacheHandler(
            WebComposerReloadSnapshotBuilder(controller).build,
            SaveComposerReloadCacheInteractor(
              ComposerReloadCacheRepositoryImpl(datasource),
            ),
          ).saveBeforeUnload,
        );
      }

      setUp(() {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        mockMailboxDashBoardController.currentComposerManager =
            _MockComposerManager();
        addTearDown(
          () => mockMailboxDashBoardController.currentComposerManager = null,
        );
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockUploadController.mapInlineAttachments).thenReturn({});
      });

      test(
        'saves synchronously and restores composer content after reload',
      () {
        const composerId = 'reload-composer';
        const emailContent = '<p>unsent draft<img src="cid:inline-1"></p>';
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.compose,
          composerId: composerId,
          savedDraftHash: 123,
          savedActionType: EmailActionType.compose,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = arguments.emailActionType;
        controller.savedActionType = arguments.savedActionType;
        controller.subjectEmail.value = 'Unsent subject';
        controller.listToEmailAddress = [
          EmailAddress(null, 'recipient@example.com'),
        ];
        controller.toEmailAddressController.text = 'typed@example.com';
        controller.listCcEmailAddress = [EmailAddress(null, 'cc@example.com')];
        controller.listBccEmailAddress = [EmailAddress(null, 'bcc@example.com')];
        controller.listReplyToEmailAddress = [
          EmailAddress(null, 'reply-to@example.com'),
        ];
        controller.hasRequestReadReceipt.value = true;
        controller.isMarkAsImportant.value = true;
        // An own-identity draft has no Sender header, so the choice must survive the reload as is.
        controller.restoreSendAnonymously(false);
        controller.screenDisplayMode.value = ScreenDisplayMode.minimize;
        controller.emailIdEditing = EmailId(Id('saved-draft'));
        controller.currentTemplateEmailId = EmailId(Id('template'));
        controller.setTextEditorWeb(emailContent);
        when(mockUploadController.attachmentsUploaded).thenReturn([
          Attachment(blobId: Id('blob-1'), name: 'note.txt'),
        ]);
        when(mockUploadController.mapInlineAttachments).thenReturn({
          'inline-1': Attachment(
            blobId: Id('inline-blob'),
            cid: 'inline-1',
            disposition: ContentDisposition.inline,
          ),
        });

        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        // beforeunload cannot await a Future: storage must already be written.
        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        final savedJson = browser_html.window.sessionStorage[
            cacheKeyFor(composerId)];
        expect(savedJson, isNotNull);

        final cache = ComposerCache.fromJson(jsonDecode(savedJson!));
        final restored = ComposerArguments.fromSessionStorageBrowser(cache);
        expect(restored.emailContents, emailContent);
        expect(restored.presentationEmail?.subject, 'Unsent subject');
        expect(restored.presentationEmail?.to?.map((address) => address.email),
            containsAll(['recipient@example.com', 'typed@example.com']));
        expect(restored.presentationEmail?.cc?.single.email, 'cc@example.com');
        expect(restored.presentationEmail?.bcc?.single.email, 'bcc@example.com');
        expect(restored.presentationEmail?.replyTo?.single.email,
            'reply-to@example.com');
        expect(restored.attachments?.single.blobId, Id('blob-1'));
        expect(restored.inlineImages?.single.blobId, Id('inline-blob'));
        expect(restored.hasRequestReadReceipt, isTrue);
        expect(restored.isMarkAsImportant, isTrue);
        expect(restored.isSendingAnonymously, isFalse);
        expect(restored.displayMode, ScreenDisplayMode.minimize);
        expect(restored.savedEmailDraftId, EmailId(Id('saved-draft')));
        expect(restored.savedEmailTemplateId, EmailId(Id('template')));
        expect(restored.savedDraftMailboxId, isNull);
        expect(restored.savedDraftHash, 123);
        expect(restored.savedActionType, EmailActionType.compose);

        ComposerArguments reloadedArguments() {
          controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
          return ComposerArguments.fromSessionStorageBrowser(ComposerCache.fromJson(
            jsonDecode(browser_html.window.sessionStorage[cacheKeyFor(composerId)]!),
          ));
        }

        controller.restoreSendAnonymously(true);
        expect(reloadedArguments().isSendingAnonymously, isTrue);

        // Neither the user nor the settings decided yet, so the restore applies the default once it loads.
        controller.hasChosenSendAnonymously = false;
        controller.isSendingAnonymouslyByDefault = null;
        expect(reloadedArguments().isSendingAnonymously, isNull);
      });

      test('restores a restricted answer as restricted after reload', () {
        const composerId = 'reload-restricted-answer';
        final arguments = ComposerArguments(composerId: composerId);
        final controller = createComposerController(composerId: composerId, arguments: arguments)
          ..composerArguments.value = arguments
          ..currentEmailActionType = EmailActionType.reply;
        controller.setTextEditorWeb('<p>answer</p>');
        registerReloadHandler(controller, createSessionDatasource(composerId));
        Get.find<ComposerRestrictedDistributionSource>()
          ..setRestricted(composerId, true)
          ..setRequired(composerId, true);
        addTearDown(() => Get.find<ComposerRestrictedDistributionSource>().clear(composerId));
        ComposerArguments reloadedArguments() {
          controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
          return ComposerArguments.fromSessionStorageBrowser(ComposerCache.fromJson(
            jsonDecode(browser_html.window.sessionStorage[cacheKeyFor(composerId)]!),
          ));
        }

        final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('answered-1')));
        controller.answering = answering;
        final restored = reloadedArguments();
        expect(restored.presentationEmail?.keywords?[RestrictedDistribution.keywordIdentifier], isTrue);
        expect(restored.answering, answering);

        controller.answering = null;
        expect(reloadedArguments().answering, EmailAnswering.unknown, reason: 'a locked composer must stay locked');
      });

      test(
        'the snapshot names the writer as Sender WHEN the default team identity is not applied yet',
      () {
        const composerId = 'reload-default-team-identity';
        final teamRoot = PresentationMailbox(
          MailboxId(Id('team-root')),
          namespace: Namespace('TeamMailbox[team@domain.tld]'),
        );
        mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
        addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.compose,
          composerId: composerId,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = arguments.emailActionType;
        controller.listFromIdentities.value = [
          Identity(id: IdentityId(Id('team-identity')), email: 'team@domain.tld'),
        ];
        controller.setTextEditorWeb('<p>hi</p>');
        registerReloadHandler(controller, createSessionDatasource(composerId));

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final cache = ComposerCache.fromJson(jsonDecode(
          browser_html.window.sessionStorage[cacheKeyFor(composerId)]!,
        ));
        expect(cache.email?.from?.single.email, 'team@domain.tld');
        expect(cache.email?.sender?.single.email, SessionFixtures.aliceSession.username.value);
      });

      group('inline images:', () {
        const composerId = 'reload-inline-images';
        final inlineImage = Attachment(
          blobId: Id('inline-blob'),
          cid: 'inline-1',
          disposition: ContentDisposition.inline,
        );

        ComposerArguments reloadWithEditorContent(String editorContent) {
          final arguments = ComposerArguments(
            emailActionType: EmailActionType.compose,
            composerId: composerId,
          );
          final controller = createComposerController(
            composerId: composerId,
            arguments: arguments,
          )..composerArguments.value = arguments;
          controller.currentEmailActionType = arguments.emailActionType;
          controller.setTextEditorWeb(editorContent);
          when(mockUploadController.mapInlineAttachments)
              .thenReturn({'inline-1': inlineImage});
          registerReloadHandler(controller, createSessionDatasource(composerId));

          controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

          final savedJson = browser_html.window.sessionStorage[
              cacheKeyFor(composerId)];
          return ComposerArguments.fromSessionStorageBrowser(
            ComposerCache.fromJson(jsonDecode(savedJson!)),
          );
        }

        test(
          'an uploaded image still in base64 in the editor restores as an '
          'inline image, not as an outside attachment',
        () {
          final restored = reloadWithEditorContent(
            '<p>hi<img id="cid:inline-1" src="data:image/png;base64,AAAA"></p>',
          );

          expect(restored.attachments, isEmpty);
          expect(restored.inlineImages?.single.blobId, Id('inline-blob'));
          expect(restored.emailContents, contains('src="cid:inline-1"'));
          expect(restored.emailContents, isNot(contains('data:image')));
        });

        test(
          'an uploaded image removed from the editor is dropped, not listed '
          'as an outside attachment',
        () {
          final restored = reloadWithEditorContent('<p>no image left</p>');

          expect(restored.attachments, isEmpty);
          expect(restored.inlineImages, isEmpty);
        });
      });

      test('uses the selected identity while its async setup is pending', () {
        const composerId = 'reload-pending-identity';
        final selectedIdentity = Identity(
          id: IdentityId(Id('selected-identity')),
          name: 'Work alias',
          email: 'alias@example.com',
        );
        final otherIdentity = Identity(
          id: IdentityId(Id('other-identity')),
          email: 'other@example.com',
        );
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.reopenComposerBrowser,
          composerId: composerId,
          selectedIdentityId: selectedIdentity.id,
          savedActionType: EmailActionType.compose,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        controller.listFromIdentities.value = [otherIdentity, selectedIdentity];
        controller.setTextEditorWeb('<p>edited content</p>');
        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final savedJson = browser_html.window.sessionStorage[cacheKeyFor(composerId)];
        final restored = ComposerArguments.fromSessionStorageBrowser(
          ComposerCache.fromJson(jsonDecode(savedJson!)),
        );
        expect(restored.selectedIdentityId, selectedIdentity.id);
        expect(restored.presentationEmail?.from?.single.email,
            'alias@example.com');

        final incomplete = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        incomplete.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        incomplete.setTextEditorWeb('<p>newer text, identity still unavailable</p>');
        registerReloadHandler(incomplete, datasource);
        incomplete.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        expect(browser_html.window.sessionStorage[cacheKeyFor(composerId)],
            savedJson);
      });

      test('uses the default identity of the loaded identities before one is selected', () {
        const composerId = 'reload-default-identity';
        final defaultIdentity = Identity(
          id: IdentityId(Id('default-identity')),
          email: 'default@example.com',
        );
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.compose,
          composerId: composerId,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.listFromIdentities.value = [defaultIdentity];
        controller.setTextEditorWeb('<p>early content</p>');
        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final restored = ComposerArguments.fromSessionStorageBrowser(
          ComposerCache.fromJson(jsonDecode(
            browser_html.window.sessionStorage[cacheKeyFor(composerId)]!,
          )),
        );
        expect(restored.selectedIdentityId, defaultIdentity.id);
        expect(restored.presentationEmail?.from?.single.email,
            'default@example.com');
      });

      test(
        'keeps the identity the user switched to, and applies its signature, '
        'after reload',
      () async {
        const composerId = 'reload-switched-identity';
        final workIdentity = Identity(
          id: IdentityId(Id('work-identity')),
          email: 'work@example.com',
          htmlSignature: Signature('<p>Work signature</p>'),
        );
        final personalIdentity = Identity(
          id: IdentityId(Id('personal-identity')),
          email: 'personal@example.com',
          htmlSignature: Signature('<p>Personal signature</p>'),
        );
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.compose,
          composerId: composerId,
          selectedIdentityId: workIdentity.id,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = EmailActionType.compose;
        controller.listFromIdentities.value = [workIdentity, personalIdentity];
        // The composer opened with the default identity, then the user
        // switched From to the personal one.
        controller.identitySelected.value = personalIdentity;
        controller.setTextEditorWeb('<p>draft</p><p>Personal signature</p>');
        registerReloadHandler(controller, createSessionDatasource(composerId));

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final restored = ComposerArguments.fromSessionStorageBrowser(
          ComposerCache.fromJson(jsonDecode(
            browser_html.window.sessionStorage[cacheKeyFor(composerId)]!,
          )),
        );
        expect(restored.selectedIdentityId, personalIdentity.id);

        // The default identity is still listed first after reload.
        final reopened = createComposerController(
          composerId: composerId,
          arguments: restored,
        )..composerArguments.value = restored;
        reopened.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        reopened.savedActionType = restored.savedActionType;
        reopened.listFromIdentities.value = [workIdentity, personalIdentity];
        reopened.richTextWebController = mockRichTextWebController;
        final editor =
            mockRichTextWebController.editorController as MockHtmlEditorController;
        clearInteractions(editor);
        when(mockTransformHtmlEmailContentInteractor.execute(any, any))
            .thenAnswer((invocation) => Stream.value(Right(
                TransformHtmlEmailContentSuccess(
                    invocation.positionalArguments.first as String))));

        await reopened.setupSelectedIdentity();

        expect(reopened.identitySelected.value, personalIdentity);
        verify(editor.insertSignature(
          argThat(contains('Personal signature')),
          allowCollapsed: false,
        )).called(1);
        verifyNever(editor.insertSignature(
          argThat(contains('Work signature')),
          allowCollapsed: anyNamed('allowCollapsed'),
        ));
      });

      test('keeps reply threading through two reload snapshots', () {
        const composerId = 'reload-reply';
        final messageId = MessageIdsHeaderValue({'original@example.com'});
        final references = MessageIdsHeaderValue({'ancestor@example.com'});
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.reply,
          composerId: composerId,
          messageId: messageId,
          references: references,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = EmailActionType.reply;
        controller.setTextEditorWeb('<p>reply body</p>');
        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        final key = cacheKeyFor(composerId);
        final firstCache = ComposerCache.fromJson(
          jsonDecode(browser_html.window.sessionStorage[key]!),
        );
        final restored = ComposerArguments.fromSessionStorageBrowser(firstCache);
        expect(restored.messageId, messageId);
        expect(restored.references?.ids,
            containsAll(['original@example.com', 'ancestor@example.com']));

        final reopened = createComposerController(
          composerId: composerId,
          arguments: restored,
        )..composerArguments.value = restored;
        reopened.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        reopened.savedActionType = restored.savedActionType;
        reopened.setTextEditorWeb('<p>edited reply body</p>');
        registerReloadHandler(reopened, datasource);
        reopened.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final secondCache = ComposerCache.fromJson(
          jsonDecode(browser_html.window.sessionStorage[key]!),
        );
        expect(secondCache.email?.inReplyTo, messageId);
        expect(secondCache.email?.references?.ids,
            containsAll(['original@example.com', 'ancestor@example.com']));
      });

      test('keeps the original draft mailbox when reopening an edited draft', () {
        const composerId = 'reload-edit-draft';
        final draftMailboxId = MailboxId(Id('original-draft-mailbox'));
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.editDraft,
          composerId: composerId,
          savedDraftMailboxId: draftMailboxId,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = EmailActionType.editDraft;
        controller.setTextEditorWeb('<p>edited draft</p>');
        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        final cache = ComposerCache.fromJson(jsonDecode(
          browser_html.window.sessionStorage[cacheKeyFor(composerId)]!,
        ));
        final restored = ComposerArguments.fromSessionStorageBrowser(cache);
        expect(restored.savedDraftMailboxId, draftMailboxId);
        expect(restored.savedActionType, EmailActionType.editDraft);

        final reopened = createComposerController(
          composerId: composerId,
          arguments: restored,
        )..composerArguments.value = restored;
        reopened.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        expect(reopened.getDraftMailboxIdForComposer(), draftMailboxId);
      });

      test('uses the latest saved draft hash instead of stale route arguments',
          () async {
        const composerId = 'reload-new-draft-hash';
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.editDraft,
          composerId: composerId,
          savedDraftHash: 123,
        );
        final controller = createComposerController(
          composerId: composerId,
          arguments: arguments,
        )..composerArguments.value = arguments;
        controller.currentEmailActionType = EmailActionType.editDraft;
        controller.setTextEditorWeb('<p>saved content</p>');
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((invocation) async =>
            invocation.namedArguments[#emailContent] as String);
        await controller.initEmailDraftHash();
        final latestHash = controller.savedEmailDraftHash;
        expect(latestHash, isNot(123));
        final datasource = createSessionDatasource(composerId);
        registerReloadHandler(controller, datasource);

        controller.onBeforeUnloadBrowserListener(html.Event('beforeunload'));

        final cache = ComposerCache.fromJson(jsonDecode(
          browser_html.window.sessionStorage[cacheKeyFor(composerId)]!,
        ));
        expect(cache.draftHash, latestHash);
      });

      test('keeps the previous snapshot when restored content is unavailable',
          () {
        const composerId = 'reload-incomplete';
        final datasource = createSessionDatasource(composerId);
        final initial = createComposerController(
          composerId: composerId,
          arguments: ComposerArguments(
            emailActionType: EmailActionType.compose,
            composerId: composerId,
          ),
        );
        initial.composerArguments.value = initial.composerArgs;
        initial.setTextEditorWeb('<p>old content</p>');
        registerReloadHandler(initial, datasource);
        initial.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        final key = cacheKeyFor(composerId);
        final previous = browser_html.window.sessionStorage[key];
        expect(previous, isNotNull);

        final restored = createComposerController(
          composerId: composerId,
          arguments: ComposerArguments(
            emailActionType: EmailActionType.reopenComposerBrowser,
            composerId: composerId,
          ),
        );
        restored.composerArguments.value = restored.composerArgs;
        restored.currentEmailActionType = EmailActionType.reopenComposerBrowser;
        registerReloadHandler(restored, datasource);
        restored.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        expect(browser_html.window.sessionStorage[key], previous);

        restored.setTextEditorWeb('<p>partial content</p>');
        restored.emailContentsViewState.value =
            Left(GetEmailContentFailure(StateError('restore failed')));
        restored.onBeforeUnloadBrowserListener(html.Event('beforeunload'));
        expect(browser_html.window.sessionStorage[key], previous);
      });
    });

    group('tearDownMobileAutoSave safety:', () {
      test(
          'periodicSnapshotTimer is active after initMobileAutoSave\n'
          'When autoSaveComposerId is set', () {
        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'timer-init-test',
        );
        addTearDown(() => ctrl.tearDownMobileAutoSave());

        ctrl.initMobileAutoSave();

        expect(ctrl.periodicSnapshotTimer?.isActive, isTrue);
      });

      test(
          'periodicSnapshotTimer is null after tearDownMobileAutoSave\n'
          'When timers were started', () {
        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'timer-teardown-test',
        );

        ctrl.initMobileAutoSave();
        ctrl.tearDownMobileAutoSave();

        expect(ctrl.periodicSnapshotTimer, isNull);
      });

      test(
          'mobileAutoSaveLifecycleListener is null after tearDownMobileAutoSave\n'
          'When listener was started', () {
        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'listener-teardown-test',
        );

        ctrl.initMobileAutoSave();
        ctrl.tearDownMobileAutoSave();

        expect(ctrl.mobileAutoSaveLifecycleListener, isNull);
      });

      test(
          'Calling tearDownMobileAutoSave twice does not throw\n'
          '— idempotent teardown', () {
        final ctrl = ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
          autoSaveComposerId: 'idempotent-teardown-test',
        );

        ctrl.initMobileAutoSave();
        ctrl.tearDownMobileAutoSave();

        expect(
          () => ctrl.tearDownMobileAutoSave(),
          returnsNormally,
        );
      });

      // tearDownMobileAutoSave is only called on Android (onClose guard).
      // With composerId = null, disposeMobileAutoSave cancels any timers and
      // invalidate is skipped. Verify no exception is thrown.
      test(
        'Should not throw\n'
        'When composerId is null and timers are not started',
      () {
        expect(
          () => composerController?.tearDownMobileAutoSave(),
          returnsNormally,
        );
      });
    });

    group('handleDrivePickResult test:', () {
      final linkDoc = DriveDocument(
        id: 'drive-doc-1',
        name: 'Report',
        size: 100,
        mimeType: 'application/pdf',
        sharingLink: Uri.parse('https://drive.example.com/report'),
      );

      late CapturingLogHandler logHandler;

      setUp(() {
        logHandler = CapturingLogHandler();
        AppLoggerRegistry.instance.registerHandler(logHandler);
        Get.put(DriveAttachmentHandler());
        composerController?.richTextMobileTabletController =
            mockRichTextMobileTabletController;
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);
        when(mockRichTextMobileTabletController.restoreMobileEditorFocus())
            .thenAnswer((_) async {});
        when(mockHtmlEditorApi.insertHtml(any)).thenAnswer((_) async {});
      });

      tearDown(() => AppLoggerRegistry.instance.resetForTesting());

      // handleDrivePickResult awaits SchedulerBinding.instance.endOfFrame on
      // mobile, which only resolves once a frame is pumped — testWidgets +
      // tester.pump() drives that, a plain test() would hang forever.
      testWidgets(
        'Should restore mobile editor focus and insert the Drive link html\n'
        'When a file is picked from Drive on mobile',
      (tester) async {
        final resultFuture = composerController?.handleDrivePickResult([linkDoc]);
        await tester.pumpAndSettle();
        await resultFuture;

        verify(mockRichTextMobileTabletController.restoreMobileEditorFocus())
            .called(1);
        final captured =
            verify(mockHtmlEditorApi.insertHtml(captureAny)).captured;
        expect(captured, hasLength(1));
        expect(captured.single as String, contains('https://drive.example.com/report'));
      });

      testWidgets(
        'Should restore focus before inserting html\n'
        'When a file is picked from Drive on mobile',
      (tester) async {
        final callOrder = <String>[];
        when(mockRichTextMobileTabletController.restoreMobileEditorFocus())
            .thenAnswer((_) async {
          callOrder.add('restoreFocus');
        });
        when(mockHtmlEditorApi.insertHtml(any)).thenAnswer((_) async {
          callOrder.add('insertHtml');
        });

        final resultFuture = composerController?.handleDrivePickResult([linkDoc]);
        await tester.pumpAndSettle();
        await resultFuture;

        expect(callOrder, ['restoreFocus', 'insertHtml']);
      });

      final attachmentDoc = DriveDocument(
        id: 'drive-doc-2',
        name: 'Report.pdf',
        size: 100,
        mimeType: 'application/pdf',
        downloadLink: Uri.parse('https://drive.example.com/report/download'),
      );

      Future<void> expectTransferFailedWithoutUpload(WidgetTester tester) async {
        final resultFuture =
            composerController?.handleDrivePickResult([attachmentDoc]);
        await tester.pumpAndSettle();
        await resultFuture;

        final captured =
            verify(mockToastManager.showMessageFailure(captureAny)).captured;
        expect(captured, hasLength(1));
        final failure = captured.single as DrivePickFailure;
        // The bare Exception marks the not-started outcome; a thrown error
        // would have come through handleDrivePickResult's catch instead.
        expect(failure.error.toString(), 'Exception');
        // No placeholder means the transfer never reached the runner.
        verifyNever(mockUploadController.addDownloadingPlaceholders(any));

        // One diagnostic for the batch, and it must not name the account.
        expect(logHandler.errorRecords, hasLength(1));
        final record = logHandler.errorRecords.single;
        expect(record.extras?.keys, isNot(contains('accountId')));
        expect(
          record.rawMessage,
          isNot(contains(AccountFixtures.aliceAccountId.id.value)),
        );
        expect(record.extras, containsPair('docCount', 1));
      }

      testWidgets(
        'Should show the transfer failure toast and never start an upload\n'
        'When jmapUrl is unavailable',
      (tester) async {
        when(mockDynamicUrlInterceptors.jmapUrl).thenReturn('');

        await expectTransferFailedWithoutUpload(tester);
      });

      testWidgets(
        'Should show the transfer failure toast and never start an upload\n'
        'When the session exposes no upload-from-url endpoint',
      (tester) async {
        // aliceSession carries no upload-from-url capability, so
        // getUploadFromUrlUri returns null even with a usable jmapUrl.
        when(mockDynamicUrlInterceptors.jmapUrl)
            .thenReturn('https://jmap.example.com/jmap');

        await expectTransferFailedWithoutUpload(tester);
      });
    });

    group('attachment size validation is injectable:', () {
      ComposerController buildController({
        required AttachmentUploadValidationService validationService,
      }) {
        return ComposerController(
          mockLocalFilePickerInteractor,
          mockLocalImagePickerInteractor,
          mockGetEmailContentInteractor,
          mockUploadController,
          mockSaveComposerCacheInteractor,
          mockDownloadImageAsBase64Interactor,
          mockTransformHtmlEmailContentInteractor,
          mockGetServerSettingInteractor,
          mockCreateNewAndSendEmailInteractor,
          mockCreateNewAndSaveEmailToDraftsInteractor,
          mockPrintEmailInteractor,
          mockComposerRepository,
          mockSaveTemplateEmailInteractor,
        )..attachmentUploadValidationService = validationService;
      }

      MockAttachmentUploadValidationService buildValidationService({required bool allowed}) {
        final validationService = MockAttachmentUploadValidationService();
        when(validationService.validateAttachment(
          context: anyNamed('context'),
          attachment: anyNamed('attachment'),
          onAllowed: anyNamed('onAllowed'),
        )).thenAnswer((invocation) async {
          if (allowed) {
            (invocation.namedArguments[#onAllowed] as VoidCallback).call();
          }
        });
        return validationService;
      }

      testWidgets(
          'Should call uploadController.initializeUploadAttachments\n'
          'When the injected validation service allows the upload', (tester) async {
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(child: const SizedBox.shrink()));
        await tester.pump();
        final context = tester.element(find.byType(SizedBox));

        final ctrl = buildController(validationService: buildValidationService(allowed: true));
        final attachment = Attachment(blobId: Id('allowed-attachment'));

        await ctrl.onAttachmentDropZoneListener(context, attachment);

        verify(mockUploadController.initializeUploadAttachments([attachment])).called(1);
      });

      testWidgets(
          'Should NOT call uploadController.initializeUploadAttachments\n'
          'When the injected validation service rejects the upload', (tester) async {
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(child: const SizedBox.shrink()));
        await tester.pump();
        final context = tester.element(find.byType(SizedBox));

        final ctrl = buildController(validationService: buildValidationService(allowed: false));
        final attachment = Attachment(blobId: Id('rejected-attachment'));

        await ctrl.onAttachmentDropZoneListener(context, attachment);

        verifyNever(mockUploadController.initializeUploadAttachments([attachment]));
      });
    });

    group('buildCreateEmailRequestForAutoSave htmlContent override:', () {
      // ADR-0086 Layer 1: _saveSnapshotToCache always passes effectiveContent
      // (fresh or lastKnownHtmlContent fallback) as htmlContent so getText()
      // is never called a second time inside buildCreateEmailRequestForAutoSave.

      const fallbackHtml = '<p>last known content</p>';
      const editorHtml = '<p>live editor content</p>';

      void arrangeComposerState() {
        final args = ComposerArguments(
          emailActionType: EmailActionType.compose,
          displayMode: ScreenDisplayMode.normal,
        );
        composerController?.composerArguments.value = args;
        composerController?.currentEmailActionType = EmailActionType.compose;
        composerController?.richTextMobileTabletController =
            mockRichTextMobileTabletController;
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((i) async =>
            i.namedArguments[const Symbol('emailContent')] as String);
      }

      test(
        'Should use provided htmlContent\n'
        'When htmlContent is non-empty — getText() must not be called',
      () async {
        arrangeComposerState();
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);
        final request = await composerController
            ?.buildCreateEmailRequestForAutoSave(htmlContent: fallbackHtml);

        expect(request, isNotNull);
        expect(request?.emailContent, equals(fallbackHtml));
        verifyNever(mockHtmlEditorApi.getText());
      });

      test(
        'Should call getContentInEditor\n'
        'When htmlContent is null',
      () async {
        arrangeComposerState();
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);
        when(mockHtmlEditorApi.getText())
            .thenAnswer((_) async => editorHtml);

        final request = await composerController
            ?.buildCreateEmailRequestForAutoSave();

        expect(request, isNotNull);
        verify(mockHtmlEditorApi.getText()).called(greaterThanOrEqualTo(1));
      });

      test(
        'Should use empty string and not call getText()\n'
        'When htmlContent is empty — ensures _saveSnapshotToCache never triggers a second getText() call',
      () async {
        arrangeComposerState();
        when(mockRichTextMobileTabletController.htmlEditorApi)
            .thenReturn(mockHtmlEditorApi);

        final request = await composerController
            ?.buildCreateEmailRequestForAutoSave(htmlContent: '');

        expect(request, isNotNull);
        expect(request?.emailContent, equals(''));
        verifyNever(mockHtmlEditorApi.getText());
      });
    });

    group('autoRefreshAllAttachments:', () {
      setUp(() {
        when(mockUploadController.inlineAttachmentsUploaded).thenReturn([]);
      });

      test(
        'should call uploadController.refreshAllAttachments '
        'when server returns non-empty attachments',
      () {
        final serverAttachment = Attachment(
          blobId: Id('blob-server-1'),
          name: 'file.png',
        );

        composerController?.autoRefreshAllAttachments([serverAttachment], []);

        verify(mockUploadController.refreshAllAttachments(
          [serverAttachment], [],
        )).called(1);
      });

      test(
        'should call uploadController.refreshAllAttachments '
        'when server returns empty lists and composer has no existing attachments',
      () {
        composerController?.initialAttachments = [];

        composerController?.autoRefreshAllAttachments([], []);

        verify(mockUploadController.refreshAllAttachments([], [])).called(1);
      });

      test(
        'should skip calling uploadController.refreshAllAttachments '
        'when server returns empty lists but composer has existing inline attachments',
      () {
        final existingInline = Attachment(blobId: Id('existing-inline'));
        when(mockUploadController.inlineAttachmentsUploaded).thenReturn([existingInline]);

        composerController?.autoRefreshAllAttachments([], []);

        verifyNever(mockUploadController.refreshAllAttachments(any, any));
      });

      test(
        'should update currentTemplateEmailId '
        'when UpdateTemplateEmailSuccess is processed',
      () async {
        final newEmailId = EmailId(Id('new-template-id'));
        final success = UpdateTemplateEmailSuccess(
          emailId: newEmailId,
          attachments: [],
          htmlBodyAttachments: [],
        );

        when(mockUploadController.inlineAttachmentsUploaded).thenReturn([]);
        composerController?.initialAttachments = [];

        // Simulate what handleClickSaveAsTemplateButton does on success
        composerController?.currentTemplateEmailId = success.emailId;
        composerController?.autoRefreshAllAttachments(
          success.attachments,
          success.htmlBodyAttachments,
        );

        expect(composerController?.currentTemplateEmailId, equals(newEmailId));
        verify(mockUploadController.refreshAllAttachments([], [])).called(1);
      });
    });

    group('setupEmailContent - link cleanup of loaded content:', () {
      final cases = <({String name, EmailActionType action, EmailId? templateId, bool cleansLinks})>[
        (name: 'Edit as new of a received email', action: EmailActionType.editAsNewEmail, templateId: null, cleansLinks: true),
        (name: 'reopening a draft', action: EmailActionType.editDraft, templateId: null, cleansLinks: false),
        (name: 'opening a saved template', action: EmailActionType.editAsNewEmail, templateId: EmailId(Id('template-1')), cleansLinks: false),
      ];

      for (final testCase in cases) {
        test(
          'Should ${testCase.cleansLinks ? '' : 'NOT '}clean the sender links\n'
          'When ${testCase.name}',
        () async {
          composerController?.currentEmailActionType = testCase.action;
          when(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: anyNamed('additionalProperties'),
          )).thenAnswer((_) => Stream.value(
              Right(GetEmailContentSuccess(htmlEmailContent: '<p>x</p>'))));

          await composerController?.setupEmailContent(ComposerArguments(
            emailActionType: testCase.action,
            displayMode: ScreenDisplayMode.normal,
            presentationEmail: PresentationEmail(id: EmailId(Id('e1'))),
            savedEmailTemplateId: testCase.templateId,
          ));

          final configuration = verify(mockGetEmailContentInteractor.execute(
            any, any, any, any, captureAny,
            additionalProperties: anyNamed('additionalProperties'),
          )).captured.single as TransformConfiguration;
          expect(
            configuration.domTransformers
                .any((transformer) => transformer is SanitizeHyperLinkTagInHtmlTransformer),
            testCase.cleansLinks,
          );
        });
      }
    });

    group('setupEmailContent - anonymity of a reopened email:', () {
      const team = 'team@domain.tld';
      const own = DelegationFixtures.aliceAddress;
      final sender = {EmailAddress('Alice Writer', DelegationFixtures.aliceAddress)};
      final teamRoot = PresentationMailbox(
        MailboxId(Id('team-root')),
        namespace: Namespace('TeamMailbox[$team]'),
      );
      final cases = <({String name, EmailActionType action, String from, Set<EmailAddress>? sender, bool fromCache, bool before, bool expected, bool mailboxesLoaded, bool contentHasFrom})>[
        (name: 'reopening a team draft without a Sender header', action: EmailActionType.editDraft, from: team, sender: null, fromCache: false, before: false, expected: true, mailboxesLoaded: true, contentHasFrom: true),
        (name: 'reopening a cached team draft without a Sender header', action: EmailActionType.editDraft, from: team, sender: null, fromCache: true, before: false, expected: true, mailboxesLoaded: true, contentHasFrom: true),
        (name: 'reopening a team draft with a Sender header', action: EmailActionType.editDraft, from: team, sender: sender, fromCache: false, before: true, expected: false, mailboxesLoaded: true, contentHasFrom: true),
        (name: 'reopening an own draft, which never has a Sender header', action: EmailActionType.editDraft, from: own, sender: null, fromCache: false, before: false, expected: false, mailboxesLoaded: true, contentHasFrom: true),
        (name: 'reopening a draft without a Sender header before the mailboxes load', action: EmailActionType.editDraft, from: team, sender: null, fromCache: false, before: false, expected: true, mailboxesLoaded: false, contentHasFrom: true),
        (name: 'editing a team email without a Sender header as new', action: EmailActionType.editAsNewEmail, from: team, sender: null, fromCache: false, before: false, expected: false, mailboxesLoaded: true, contentHasFrom: true),
        (name: 'reopening a team draft whose content was fetched without From', action: EmailActionType.editDraft, from: team, sender: null, fromCache: false, before: false, expected: true, mailboxesLoaded: true, contentHasFrom: false),
        (name: 'reopening a cached own draft whose content holds no From', action: EmailActionType.editDraft, from: own, sender: null, fromCache: true, before: false, expected: false, mailboxesLoaded: true, contentHasFrom: false),
      ];

      setUp(() => mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot});
      tearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});

      for (final testCase in cases) {
        test('SHOULD ${testCase.expected ? '' : 'NOT '}send anonymously WHEN ${testCase.name}', () async {
          if (!testCase.mailboxesLoaded) mockMailboxDashBoardController.mailboxesOverride = {};
          composerController?.currentEmailActionType = testCase.action;
          composerController?.isSendingAnonymously.value = testCase.before;
          final from = {EmailAddress(null, testCase.from)};
          final email = Email(
            id: EmailId(Id('e1')),
            from: testCase.contentHasFrom ? from : null,
            sender: testCase.sender,
          );
          when(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: anyNamed('additionalProperties'),
          )).thenAnswer((_) => Stream.value(Right(testCase.fromCache
              ? GetEmailContentFromCacheSuccess(htmlEmailContent: '<p>x</p>', emailCurrent: email)
              : GetEmailContentSuccess(htmlEmailContent: '<p>x</p>', emailCurrent: email))));

          await composerController?.setupEmailContent(ComposerArguments(
            emailActionType: testCase.action,
            displayMode: ScreenDisplayMode.normal,
            presentationEmail: PresentationEmail(id: EmailId(Id('e1')), from: from),
          ));

          expect(composerController?.isSendingAnonymously.value, testCase.expected);
        });
      }

      test('SHOULD keep the anonymity the user chose WHEN the draft content loads after the choice', () async {
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.isSendingAnonymously.value = false;
        final from = {EmailAddress(null, 'team@domain.tld')};
        when(mockGetEmailContentInteractor.execute(
          any, any, any, any, any,
          additionalProperties: anyNamed('additionalProperties'),
        )).thenAnswer((_) => Stream.value(Right(GetEmailContentSuccess(
          htmlEmailContent: '<p>x</p>',
          emailCurrent: Email(
            id: EmailId(Id('e1')),
            from: from,
            sender: {EmailAddress(null, DelegationFixtures.aliceAddress)},
          ),
        ))));

        composerController?.toggleSendAnonymously();
        await composerController?.setupEmailContent(ComposerArguments(
          emailActionType: EmailActionType.editDraft,
          displayMode: ScreenDisplayMode.normal,
          presentationEmail: PresentationEmail(id: EmailId(Id('e1')), from: from),
        ));

        expect(composerController?.isSendingAnonymously.value, isTrue);
      });

      test('SHOULD keep my anonymity default of the new identity WHEN the draft content loads after an identity change', () async {
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.isSendingAnonymouslyByDefault = true;
        composerController?.isSendingAnonymously.value = false;
        final from = {EmailAddress(null, 'team@domain.tld')};
        when(mockGetEmailContentInteractor.execute(
          any, any, any, any, any,
          additionalProperties: anyNamed('additionalProperties'),
        )).thenAnswer((_) => Stream.value(Right(GetEmailContentSuccess(
          htmlEmailContent: '<p>x</p>',
          emailCurrent: Email(
            id: EmailId(Id('e1')),
            from: from,
            sender: {EmailAddress(null, DelegationFixtures.aliceAddress)},
          ),
        ))));

        await composerController?.onChangeIdentity(null);
        await composerController?.setupEmailContent(ComposerArguments(
          emailActionType: EmailActionType.editDraft,
          displayMode: ScreenDisplayMode.normal,
          presentationEmail: PresentationEmail(id: EmailId(Id('e1')), from: from),
        ));

        expect(composerController?.isSendingAnonymously.value, isTrue);
      });
    });

    group('setupEmailContent - mailto textEditorWeb:', () {
      for (final actionType in [
        EmailActionType.composeFromMailtoUri,
        EmailActionType.composeFromUnsubscribeMailtoLink,
      ]) {
        test(
          'Should NOT set textEditorWeb\n'
          'When $actionType with empty body\n'
          'So that web editor falls back to editorStartTags (2 blank lines before signature)',
        () async {
          PlatformInfo.isTestingForWeb = true;
          try {
            composerController?.currentEmailActionType = actionType;
            final arguments = ComposerArguments(
              emailActionType: actionType,
              displayMode: ScreenDisplayMode.normal,
              body: '',
            );

            await composerController?.setupEmailContent(arguments);

            expect(composerController?.textEditorWeb, isNull);
          } finally {
            PlatformInfo.isTestingForWeb = false;
          }
        });

        test(
          'Should set textEditorWeb to the body as escaped plain text\n'
          'When $actionType with non-empty body',
        () async {
          PlatformInfo.isTestingForWeb = true;
          try {
            composerController?.currentEmailActionType = actionType;
            const body = 'Hello from mailto body\nSecond line';
            final arguments = ComposerArguments(
              emailActionType: actionType,
              displayMode: ScreenDisplayMode.normal,
              body: body,
            );

            await composerController?.setupEmailContent(arguments);

            expect(
              composerController?.textEditorWeb,
              equals('<div>Hello from mailto body<br>Second line</div>'),
            );
          } finally {
            PlatformInfo.isTestingForWeb = false;
          }
        });

        test(
          'Should NOT interpret markup from the mailto body\n'
          'When $actionType with a body containing HTML',
        () async {
          PlatformInfo.isTestingForWeb = true;
          try {
            composerController?.currentEmailActionType = actionType;
            final arguments = ComposerArguments(
              emailActionType: actionType,
              displayMode: ScreenDisplayMode.normal,
              body: '<img src=x onerror="alert(1)">',
            );

            await composerController?.setupEmailContent(arguments);

            expect(composerController?.textEditorWeb, isNot(contains('<img')));
            expect(composerController?.textEditorWeb, contains('&lt;img'));
          } finally {
            PlatformInfo.isTestingForWeb = false;
          }
        });
      }
    });

    group('onLocalFileDropZoneListener test:', () {
      testWidgets(
        'Should reset localFileDraggableAppState to inActive\n'
        'When files are dropped onto the composer drop zone',
      (tester) async {
        await tester.runAsync(() async {
          // arrange
          mockMailboxDashBoardController.localFileDraggableAppState.value =
            DraggableAppState.active;

          late BuildContext capturedContext;
          await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
            child: Builder(builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            }),
          ));
          await tester.pump();

          // act
          // The state is reset synchronously at the very start of the listener,
          // before any awaited drop processing, so it is already updated right
          // after the (unawaited) call.
          composerController?.onLocalFileDropZoneListener(
            context: capturedContext,
            details: const DropDoneDetails(
              files: [],
              localPosition: Offset.zero,
              globalPosition: Offset.zero,
            ),
            maxWidth: 600,
          );

          // assert
          expect(
            mockMailboxDashBoardController.localFileDraggableAppState.value,
            DraggableAppState.inActive,
          );

          // Let the asynchronous drop processing (loading dialog/toast) settle.
          await tester.pump(const Duration(seconds: 1));
        });
      });

      group('error toast:', () {
        late Directory dropDir;

        setUp(() => dropDir = Directory.systemTemp.createTempSync('composer-drop'));
        tearDown(() => dropDir.deleteSync(recursive: true));

        Directory folder(String name) => Directory('${dropDir.path}/$name')..createSync();

        testWidgets('Should name the folder When only one folder is dropped', (tester) async {
          final message = await _dropAndCaptureErrorToast(
            tester, composerController!, mockAppToast, [XFile(folder('docs').path)]);

          expect(message, 'Cannot upload this folder as attachment');
        });

        testWidgets('Should name the folders When only folders are dropped', (tester) async {
          final message = await _dropAndCaptureErrorToast(
            tester, composerController!, mockAppToast, [XFile(folder('docs').path), XFile(folder('photos').path)]);

          expect(message, 'Cannot upload these folders as attachments');
        });

        testWidgets('Should show the file toast When nothing is dropped', (tester) async {
          final message = await _dropAndCaptureErrorToast(tester, composerController!, mockAppToast, []);

          expect(message, 'Can not upload this file as attachments');
        });

        testWidgets('Should show the file toast When a folder is dropped with a file that cannot be read', (tester) async {
          final note = File('${dropDir.path}/note.txt')..writeAsStringSync('hello drop');

          final message = await _dropAndCaptureErrorToast(
            tester, composerController!, mockAppToast, [XFile(folder('docs').path), _SizeFailingXFile(note.path)]);

          expect(message, 'Can not upload this file as attachments');
        });

        testWidgets('Should name the folder When a folder is dropped with a readable file', (tester) async {
          final validationService = MockAttachmentUploadValidationService();
          composerController!.attachmentUploadValidationService = validationService;
          final note = File('${dropDir.path}/note.txt')..writeAsStringSync('hello drop');

          final message = await _dropAndCaptureErrorToast(
            tester, composerController!, mockAppToast, [XFile(folder('docs').path), XFile(note.path)]);

          expect(message, 'Cannot upload this folder as attachment');
          final files = verify(validationService.validateFiles(
            context: anyNamed('context'),
            files: captureAnyNamed('files'),
            onAllowed: anyNamed('onAllowed'),
          )).captured.single as List<FileInfo>;
          expect(files.map((file) => file.fileName), ['note.txt']);
        });
      });
    });

    group('isEmailBodyNotReady test:', () {
      final contentLoaded = Right<Failure, Success>(
        GetEmailContentSuccess(htmlEmailContent: 'content'),
      );

      test(
        'Should return true\n'
        'When email content is still loading',
      () {
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentLoading());

        expect(composerController?.isEmailBodyNotReady, isTrue);
      });

      test(
        'Should return true\n'
        'When editor is not loaded on mobile',
      () {
        composerController?.isEmailBodyLoaded = false;
        composerController?.emailContentsViewState.value = contentLoaded;

        expect(composerController?.isEmailBodyNotReady, isTrue);
      });

      test(
        'Should return false\n'
        'When content is loaded and editor is loaded',
      () {
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value = contentLoaded;

        expect(composerController?.isEmailBodyNotReady, isFalse);
      });

      test(
        'Should return false\n'
        'When email content loading failed and editor is loaded',
      () {
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value =
          Left(GetEmailContentFailure(Exception('failure')));

        expect(composerController?.isEmailBodyNotReady, isFalse);
      });

      test(
        'Should return true\n'
        'When editor is not loaded on web and composer content is visible',
      () {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.isEmailBodyLoaded = false;
        composerController?.screenDisplayMode.value = ScreenDisplayMode.normal;
        composerController?.emailContentsViewState.value = contentLoaded;

        expect(composerController?.isEmailBodyNotReady, isTrue);
      });

      test(
        'Should return false\n'
        'When editor is not loaded on web and composer is minimized',
      () {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        composerController?.isEmailBodyLoaded = false;
        composerController?.screenDisplayMode.value = ScreenDisplayMode.minimize;
        composerController?.emailContentsViewState.value = contentLoaded;

        expect(composerController?.isEmailBodyNotReady, isFalse);
      });
    });

    // A chip menu moves focus from the recipient text field to its FocusScope.
    group('hasInputFieldFocused on web:', () {
      setUp(() => PlatformInfo.isTestingForWeb = true);
      tearDown(() => PlatformInfo.isTestingForWeb = false);

      test(
        'Should be true\n'
        'When a recipient FocusScope keeps focus without its text field',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.to, true);

        expect(await composerController!.hasInputFieldFocused(), isTrue);
      });

      test(
        'Should be false\n'
        'When the recipient FocusScope lost focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.to, true);
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.to, false);

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When a focused recipient row is deleted',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.cc, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.deleteEmailAddressType(PrefixEmailAddress.cc);

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When the composer minimizes while a recipient FocusScope has focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.to, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.setScreenDisplayMode(ScreenDisplayMode.minimize);

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When recipient rows collapse while a recipient FocusScope has focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.cc, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.hideAllRecipientsFields();

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When the minimize button is pressed while a recipient FocusScope has focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.to, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.displayScreenTypeComposerAction(ScreenDisplayMode.minimize);

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When recipient rows collapse to To while a recipient FocusScope has focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.cc, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.hideAllRecipientsFieldsExceptTo();

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });

      test(
        'Should be false\n'
        'When mobile recipient inputs are enabled while a recipient FocusScope has focus',
      () async {
        composerController!.onEmailAddressFocusChange(PrefixEmailAddress.cc, true);
        expect(await composerController!.hasInputFieldFocused(), isTrue);

        composerController!.handleEnableRecipientsInputOnMobileAction(true);

        expect(await composerController!.hasInputFieldFocused(), isFalse);
      });
    });

    group('isEditedEmailContentLoadFailed test:', () {
      const editingActionTypes = [
        EmailActionType.editDraft,
        EmailActionType.editAsNewEmail,
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
      ];

      for (final actionType in editingActionTypes) {
        test(
          'Should return true\n'
          'When email content loading failed for $actionType',
        () {
          composerController?.currentEmailActionType = actionType;
          composerController?.emailContentsViewState.value =
            Left(GetEmailContentFailure(Exception('failure')));

          expect(composerController?.isEditedEmailContentLoadFailed, isTrue);
        });

        test(
          'Should return false\n'
          'When email content is empty (EmptyEmailContentException) for $actionType',
        () {
          composerController?.currentEmailActionType = actionType;
          composerController?.emailContentsViewState.value =
            Left(GetEmailContentFailure(EmptyEmailContentException()));

          expect(composerController?.isEditedEmailContentLoadFailed, isFalse);
        });
      }

      test(
        'Should return false\n'
        'When email content loading failed for a non editing action type',
      () {
        composerController?.currentEmailActionType = EmailActionType.reply;
        composerController?.emailContentsViewState.value =
          Left(GetEmailContentFailure(Exception('failure')));

        expect(composerController?.isEditedEmailContentLoadFailed, isFalse);
      });

      test(
        'Should return false\n'
        'When email content is loaded while editing a draft',
      () {
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentSuccess(htmlEmailContent: 'content'));

        expect(composerController?.isEditedEmailContentLoadFailed, isFalse);
      });

      test(
        'Should return false\n'
        'When email content is still loading while editing a draft',
      () {
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentLoading());

        expect(composerController?.isEditedEmailContentLoadFailed, isFalse);
      });
    });

    group('handleClickSendButton guards on email body test:', () {
      Future<BuildContext> pumpContext(WidgetTester tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
          child: Builder(builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          }),
        ));
        await tester.pump();
        return capturedContext;
      }

      void arrangeOtherwiseSendableEmail() {
        final validationService = MockAttachmentUploadValidationService();
        when(validationService.isExceededMaxSizeAttachmentsPerEmail()).thenReturn(false);
        when(mockUploadController.allUploadAttachmentsCompleted).thenReturn(true);
        composerController!
          ..attachmentUploadValidationService = validationService
          ..isEnableEmailSendButton.value = true
          ..subjectEmail.value = 'subject';
      }

      void showBobWith(Set<CapabilityIdentifier> capabilities) {
        mockMailboxDashBoardController.currentSession =
            DelegationFixtures.sessionWithBobCapabilities(capabilities);
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        addTearDown(() {
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountIdOverride = null;
        });
      }

      testWidgets(
        'Should show the sending not allowed dialog and not send the email\n'
        'When send is clicked while the shown mailbox has no submission capability',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        showBobWith({CapabilityIdentifier.jmapMail});

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.of(context).sendingNotAllowedFromThisMailbox),
          findsOneWidget,
        );
        verifyNever(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
        ));
      });

      testWidgets(
        'Should go on to the next send check\n'
        'When send is clicked while the shown mailbox has the submission capability',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentLoading());
        showBobWith({CapabilityIdentifier.jmapMail, CapabilityIdentifier.jmapSubmission});

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.of(context).messageDialogSendEmailContentLoading),
          findsOneWidget,
        );
        expect(
          find.text(AppLocalizations.of(context).sendingNotAllowedFromThisMailbox),
          findsNothing,
        );
      });

      testWidgets(
        'Should show the content loading dialog and not send the email\n'
        'When send is clicked while email content is still loading',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentLoading());

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.of(context).messageDialogSendEmailContentLoading),
          findsOneWidget,
        );
        verifyNever(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
        ));
      });

      testWidgets(
        'Should show the content load failed dialog and not send the email\n'
        'When send is clicked after draft content failed to load',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.emailContentsViewState.value =
          Left(GetEmailContentFailure(Exception('failure')));

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.of(context).messageDialogSendEmailContentLoadFailed),
          findsOneWidget,
        );
        verifyNever(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
        ));
      });

      Future<void> expectGuardDialogShownAgainAfterDismiss(
        WidgetTester tester,
        BuildContext context,
        String message,
      ) async {
        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppLocalizations.of(context).got_it));
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(find.text(message), findsOneWidget);
      }

      testWidgets(
        'Should show the content loading dialog again\n'
        'When send is clicked again after dismissing the content loading dialog',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.emailContentsViewState.value =
          Right(GetEmailContentLoading());

        await expectGuardDialogShownAgainAfterDismiss(
          tester,
          context,
          AppLocalizations.of(context).messageDialogSendEmailContentLoading,
        );
      });

      testWidgets(
        'Should show the content load failed dialog again\n'
        'When send is clicked again after dismissing the content load failed dialog',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.currentEmailActionType = EmailActionType.editDraft;
        composerController?.emailContentsViewState.value =
          Left(GetEmailContentFailure(Exception('failure')));

        await expectGuardDialogShownAgainAfterDismiss(
          tester,
          context,
          AppLocalizations.of(context).messageDialogSendEmailContentLoadFailed,
        );
      });

      testWidgets(
        'Should send the email again\n'
        'When send is clicked again after dismissing the domain activation pending dialog',
      (tester) async {
        final context = await pumpContext(tester);
        arrangeOtherwiseSendableEmail();
        composerController?.isEmailBodyLoaded = true;
        composerController?.composerArguments.value = ComposerArguments();
        when(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
        )).thenAnswer((_) => Stream.value(
          Left(SendEmailFailure(exception: ForbiddenToSendException())),
        ));

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(LinagoraDialog.primaryActionKey));
        await tester.pumpAndSettle();
        expect(find.byType(DomainActivationPendingDialog), findsNothing);

        composerController?.handleClickSendButton(context);
        await tester.pumpAndSettle();

        expect(find.byType(DomainActivationPendingDialog), findsOneWidget);
        verify(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
        )).called(2);
        verify(mockMailboxDashBoardController
            .deleteEmailPermanentlyInBackground(null))
            .called(2);
      });
    });

    group('setupEmailRequestReadReceiptFlag:', () {
      late ProviderContainer serverSettingsContainer;
      late ServerSettingsCache serverSettingsCache;

      // Extension reads capabilityServerSettings off the session (not a mockable member).
      Session sessionWithServerSettings() {
        final base = SessionFixtures.aliceSession;
        final alice = base.accounts[AccountFixtures.aliceAccountId]!;
        return Session(
          {
            ...base.capabilities,
            capabilityServerSettings: DefaultCapability(<String, dynamic>{}),
          },
          {
            AccountFixtures.aliceAccountId: Account(
              alice.name,
              alice.isPersonal,
              alice.isReadOnly,
              {
                ...alice.accountCapabilities,
                capabilityServerSettings: DefaultCapability(<String, dynamic>{}),
              },
            ),
          },
          {
            ...base.primaryAccounts,
            capabilityServerSettings: AccountFixtures.aliceAccountId,
          },
          base.username,
          base.apiUrl,
          base.downloadUrl,
          base.uploadUrl,
          base.eventSourceUrl,
          base.state,
        );
      }

      setUp(() {
        mockMailboxDashBoardController.currentSession = sessionWithServerSettings();
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => '');
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        composerController!.currentEmailActionType = EmailActionType.compose;
        composerController!.hasRequestReadReceipt.value = false;
        composerController!.isSendingAnonymously.value = false;
        composerController!.isSendingAnonymouslyByDefault = false;
        serverSettingsContainer = ProviderContainer();
        serverSettingsCache = RiverpodServerSettingsCache(serverSettingsContainer);
        Get.put<ServerSettingsCache>(serverSettingsCache);
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(
          ActiveAccount.personal(DelegationFixtures.session()),
        );
      });

      tearDown(() {
        Get.delete<ServerSettingsCache>();
        serverSettingsContainer.dispose();
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(null);
      });

      Future<bool> baselineMatchesComposer() async {
        final baseline = composerController!.savedEmailDraftHash;
        await composerController!.updateSavedEmailDraftHash();
        return composerController!.savedEmailDraftHash == baseline;
      }

      void stubServerSettings(TMailServerSettingOptions options) {
        when(mockGetServerSettingInteractor.execute(any)).thenAnswer(
          (_) => Stream.value(Right(GetServerSettingSuccess(options))),
        );
      }

      test(
        'SHOULD read my settings, apply only the anonymity default and keep hasRequestReadReceipt false '
        'WHEN a delegated account is shown',
        () async {
          mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
              ShownAccountCapabilities.of(ActiveAccount.delegated(
            DelegationFixtures.session(),
            DelegationFixtures.bobAccountId,
          ));
          stubServerSettings(TMailServerSettingOptions(
            alwaysReadReceipts: true,
            sendAnonymouslyAsTeam: true,
          ));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          verify(mockGetServerSettingInteractor.execute(DelegationFixtures.aliceAccountId))
              .called(1);
          expect(composerController!.hasRequestReadReceipt.value, isFalse);
          expect(composerController!.isSendingAnonymously.value, isTrue);
        },
      );

      test(
        'SHOULD apply the anonymity default of my settings '
        'WHEN a new email is composed',
        () async {
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.isSendingAnonymouslyByDefault, isTrue);
        },
      );

      test(
        'SHOULD keep the anonymity the user chose '
        'WHEN my settings arrive later with anonymity off',
        () async {
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: false));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          composerController!.toggleSendAnonymously();
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.isSendingAnonymouslyByDefault, isFalse);
        },
      );

      test(
        'SHOULD keep sending with my name '
        'WHEN the user turns anonymity on then off while my settings load with anonymity on',
        () async {
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          composerController!.toggleSendAnonymously();
          composerController!.toggleSendAnonymously();
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isFalse);
        },
      );

      for (final actionType in [
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
      ]) {
        test(
          'SHOULD keep the anonymity the user chose '
          'WHEN the composer restored by $actionType without an anonymity choice gets my settings later',
          () async {
            composerController!.currentEmailActionType = actionType;
            stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: false));

            composerController!.setupEmailRequestReadReceiptFlag(
              ComposerArguments(emailActionType: actionType, hasRequestReadReceipt: false),
            );
            composerController!.toggleSendAnonymously();
            await pumpEventQueue();

            expect(composerController!.isSendingAnonymously.value, isTrue);
          },
        );
      }

      test(
        'SHOULD NOT count the anonymity default as an edit '
        'WHEN a composer restored without an anonymity choice gets my settings',
        () async {
          composerController!.currentEmailActionType = EmailActionType.restoreComposerFromPersistentCache;
          await composerController!.updateSavedEmailDraftHash();
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.restoreComposerFromPersistentCache,
              hasRequestReadReceipt: false,
            ),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(await baselineMatchesComposer(), isTrue);
        },
      );

      test(
        'SHOULD ask to save on close '
        'WHEN the toggle changed after the saved draft was submitted',
        () async {
          composerController!.isSendingAnonymously.value = true;

          await composerController!.updateSavedEmailDraftHash(isSendingAnonymously: false);

          expect(await baselineMatchesComposer(), isFalse);
        },
      );

      test(
        'SHOULD keep the composer unchanged '
        'WHEN the toggle still matches the saved draft',
        () async {
          composerController!.isSendingAnonymously.value = true;

          await composerController!.updateSavedEmailDraftHash(isSendingAnonymously: true);

          expect(await baselineMatchesComposer(), isTrue);
        },
      );

      test(
        'SHOULD keep the recovered content unsaved '
        'WHEN a composer restored without a baseline gets my settings',
        () async {
          composerController!.currentEmailActionType = EmailActionType.restoreComposerFromPersistentCache;
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.restoreComposerFromPersistentCache,
              hasRequestReadReceipt: false,
            ),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.savedEmailDraftHash, isNull);
        },
      );

      test(
        'SHOULD keep an edit made while the default applies unsaved '
        'WHEN a restored composer gets my settings',
        () async {
          composerController!.currentEmailActionType = EmailActionType.restoreComposerFromPersistentCache;
          await composerController!.updateSavedEmailDraftHash();
          final firstRead = Completer<String>();
          var reads = 0;
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) => ++reads == 1 ? firstRead.future : Future.value(''));
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.restoreComposerFromPersistentCache,
              hasRequestReadReceipt: false,
            ),
          );
          await pumpEventQueue();
          expect(reads, 1);
          composerController!.setSubjectEmail('Edited while the default applied');
          firstRead.complete('');
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(await baselineMatchesComposer(), isFalse);
        },
      );

      test(
        'SHOULD cache no anonymity choice '
        'WHEN a reload happens while the late default applies',
        () async {
          composerController!.currentEmailActionType = EmailActionType.restoreComposerFromPersistentCache;
          await composerController!.updateSavedEmailDraftHash();
          composerController!.isSendingAnonymouslyByDefault = null;
          final contentRead = Completer<String>();
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((_) => contentRead.future);
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.restoreComposerFromPersistentCache,
              hasRequestReadReceipt: false,
            ),
          );
          await pumpEventQueue();
          expect(composerController!.sendAnonymouslyToCache, isNull);

          contentRead.complete('');
          await pumpEventQueue();
          expect(composerController!.sendAnonymouslyToCache, isTrue);
        },
      );

      test(
        'SHOULD apply my late default '
        'WHEN the identity of a composer restored with an anonymity choice changes before my settings load',
        () async {
          composerController!.currentEmailActionType = EmailActionType.reopenComposerBrowser;
          composerController!.isSendingAnonymouslyByDefault = null;
          final settings = StreamController<Either<Failure, Success>>();
          addTearDown(settings.close);
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) => settings.stream);

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.reopenComposerBrowser,
              hasRequestReadReceipt: false,
              isSendingAnonymously: false,
            ),
          );
          await composerController!.onChangeIdentity(null);
          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
        },
      );

      test(
        'SHOULD wait for my anonymity default before a team send '
        'WHEN the user sends before my settings load',
        () async {
          final teamRoot = PresentationMailbox(
            MailboxId(Id('team-root')),
            namespace: Namespace('TeamMailbox[team@domain.tld]'),
          );
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() {
            mockMailboxDashBoardController.mailboxesOverride = {};
            composerController!.identitySelected.value = null;
          });
          composerController!.identitySelected.value = Identity(
            id: IdentityId(Id('team-identity')),
            email: 'team@domain.tld',
          );
          composerController!.isSendingAnonymouslyByDefault = null;
          final settings = StreamController<Either<Failure, Success>>();
          addTearDown(settings.close);
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) => settings.stream);

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          var ready = false;
          unawaited(composerController!.waitForTeamAnonymityDefault().then((_) => ready = true));
          await pumpEventQueue();
          expect(ready, isFalse);

          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await pumpEventQueue();

          expect(ready, isTrue);
          expect(composerController!.teamMailboxSender, isNull);
        },
      );

      void selectIdentity(String email) {
        final teamRoot = PresentationMailbox(
          MailboxId(Id('team-root')),
          namespace: Namespace('TeamMailbox[team@domain.tld]'),
        );
        mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
        addTearDown(() {
          mockMailboxDashBoardController.mailboxesOverride = {};
          composerController!.identitySelected.value = null;
        });
        composerController!.identitySelected.value = Identity(
          id: IdentityId(Id(email.split('@').first)),
          email: email,
        );
      }

      StreamController<Either<Failure, Success>> pendingSettings() {
        composerController!.isSendingAnonymouslyByDefault = null;
        final settings = StreamController<Either<Failure, Success>>();
        addTearDown(() async {
          if (settings.isClosed) return;
          settings.add(Left(GetServerSettingFailure(Exception('test ended'))));
          await settings.close();
        });
        when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) => settings.stream);
        return settings;
      }

      Future<bool> isReadyBeforeSettingsLoad() async {
        var ready = false;
        unawaited(composerController!.waitForTeamAnonymityDefault().then((_) => ready = true));
        await pumpEventQueue();
        return ready;
      }

      test(
        'SHOULD not wait for my settings '
        'WHEN the user sends from a personal identity before they load',
        () async {
          selectIdentity('alice@domain.tld');
          pendingSettings();

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          expect(await isReadyBeforeSettingsLoad(), isTrue);
        },
      );

      test(
        'SHOULD not wait for my settings '
        'WHEN the user already chose the anonymity of a team send',
        () async {
          selectIdentity('team@domain.tld');
          pendingSettings();

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          composerController!.toggleSendAnonymously();

          expect(await isReadyBeforeSettingsLoad(), isTrue);
        },
      );

      test(
        'SHOULD keep the restored read receipt '
        'WHEN a composer restored without an anonymity choice gets my settings',
        () async {
          composerController!.currentEmailActionType = EmailActionType.restoreComposerFromPersistentCache;
          stubServerSettings(TMailServerSettingOptions(
            alwaysReadReceipts: true,
            sendAnonymouslyAsTeam: true,
          ));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(
              emailActionType: EmailActionType.restoreComposerFromPersistentCache,
              hasRequestReadReceipt: false,
            ),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.hasRequestReadReceipt.value, isFalse);
        },
      );

      for (final saved in <(String, Success)>[
        ('creates', SaveEmailAsDraftsSuccess(EmailId(Id('draft')), null)),
        ('updates', UpdateEmailDraftsSuccess(emailId: EmailId(Id('draft')), attachments: const [], htmlBodyAttachments: const [])),
      ]) {
        testWidgets(
          'SHOULD ask to save on close '
          'WHEN my anonymous default loads while a team draft save ${saved.$1} it',
          (tester) async {
            final context = await pumpSendContext(tester);
            selectIdentity('team@domain.tld');
            final settings = pendingSettings();
            composerController!.setupEmailRequestReadReceiptFlag(
              ComposerArguments(emailActionType: EmailActionType.compose),
            );
            final save = StreamController<Either<Failure, Success>>();
            addTearDown(save.close);
            when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
              createEmailRequest: anyNamed('createEmailRequest'),
              cancelToken: anyNamed('cancelToken'),
            )).thenAnswer((_) => save.stream);

            composerController!.handleClickSaveAsDraftsButton(context);
            await tester.pump();
            settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
            await settings.close();
            await tester.pump();
            await tester.pump();
            expect(composerController!.isSendingAnonymously.value, isTrue);
            save.add(Right(saved.$2));
            await tester.pumpAndSettle();

            expect(await baselineMatchesComposer(), isFalse);
          },
        );
      }

      for (final saved in <(String, Success)>[
        ('creates', SaveEmailAsDraftsSuccess(EmailId(Id('draft')), null)),
        ('updates', UpdateEmailDraftsSuccess(emailId: EmailId(Id('draft')), attachments: const [], htmlBodyAttachments: const [])),
      ]) {
        testWidgets(
          'SHOULD ask to save on close '
          'WHEN the account gains the dr label while an unrestricted save of a restricted draft ${saved.$1} it',
          (tester) async {
            final statusContainer = containerWithChangingStatus();
            addTearDown(statusContainer.dispose);
            final restrictedSource = putComposerRestrictedDistributionSource(statusContainer);
            changeRestrictedDistributionStatus(statusContainer, RestrictedDistributionStatus.off);
            restrictedSource.setRestricted(composerController!.composerId, true);
            final context = await pumpSendContext(tester);
            final save = StreamController<Either<Failure, Success>>();
            addTearDown(save.close);
            when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
              createEmailRequest: anyNamed('createEmailRequest'),
              cancelToken: anyNamed('cancelToken'),
            )).thenAnswer((_) => save.stream);

            composerController!.handleClickSaveAsDraftsButton(context);
            await tester.pump();
            changeRestrictedDistributionStatus(statusContainer, RestrictedDistributionStatus.on);
            await tester.pump();
            expect(composerController!.isRestrictedDistribution, isTrue);
            save.add(Right(saved.$2));
            await tester.pumpAndSettle();

            expect(await baselineMatchesComposer(), isFalse);
          },
        );
      }

      testWidgets(
        'SHOULD save what a locked draft answers '
        'WHEN it is read from the server before the save',
        (tester) async {
          final draftId = EmailId(Id('draft-1'));
          final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('answered-1')));
          final interactor = _FakeGetEmailByIdInteractor()
            ..resultsById[draftId] = Right(GetEmailByIdSuccess(PresentationEmail(
                emailHeader: [EmailHeader(EmailAnswering.headerName, answering.headerValue)])))
            ..emit(Right(GetEmailByIdSuccess(PresentationEmail(keywords: {RestrictedDistribution.keywordIdentifier: true}))));
          Get.put<GetEmailByIdInteractor>(interactor);
          addTearDown(() => Get.delete<GetEmailByIdInteractor>(force: true));
          final context = await pumpSendContext(tester);
          composerController!
            ..currentEmailActionType = EmailActionType.editDraft
            ..composerArguments.value = ComposerArguments(
              emailActionType: EmailActionType.editDraft,
              presentationEmail: PresentationEmail(id: draftId),
            );
          Get.find<ComposerRestrictedDistributionSource>()
            ..setRestricted(composerController!.composerId, true)
            ..setRequired(composerController!.composerId, true);
          when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).thenAnswer((_) => Stream.value(Right(SaveEmailAsDraftsSuccess(draftId, null))));

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();

          final request = verify(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).captured.single as CreateEmailRequest;
          expect(request.answering, answering);
          expect(interactor.skipCacheById[draftId], isTrue);
        },
      );

      testWidgets('SHOULD send a locked answer as restricted and naming what it answers', (tester) async {
        final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('answered-1')));
        final context = await pumpSendContext(tester);
        Get.find<ComposerRestrictedDistributionSource>()
          ..setRestricted(composerController!.composerId, true)
          ..setRequired(composerController!.composerId, true);
        composerController!
          ..answering = answering
          ..listToEmailAddress = [EmailAddress(null, 'recipient@example.com')];

        composerController!.handleClickSendButton(context);
        await tester.pumpAndSettle();

        final request = verify(mockCreateNewAndSendEmailInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
        )).captured.single as CreateEmailRequest;
        expect(request.isRestrictedDistribution, isTrue);
        expect(request.isRestrictedDistributionRequired, isTrue);
        expect(request.answering, answering);
      });

      group('a locked draft that names no answered email', () {
        final draftId = EmailId(Id('draft-1'));
        late _FakeGetEmailByIdInteractor interactor;
        late String editorContent;

        /// A reply draft of another client: it has headers, but no X-Twake-Answering.
        Future<BuildContext> openLockedDraft(WidgetTester tester) async {
          interactor = _FakeGetEmailByIdInteractor()
            ..resultsById[draftId] = Right(GetEmailByIdSuccess(PresentationEmail(
              emailHeader: [EmailHeader('In-Reply-To', '<answered@example.com>')],
            )));
          Get.put<GetEmailByIdInteractor>(interactor);
          addTearDown(() => Get.delete<GetEmailByIdInteractor>(force: true));
          final context = await pumpSendContext(tester);
          editorContent = 'typed before Save';
          composerController!.richTextMobileTabletController = mockRichTextMobileTabletController;
          when(mockRichTextMobileTabletController.htmlEditorApi).thenReturn(mockHtmlEditorApi);
          when(mockHtmlEditorApi.getText()).thenAnswer((_) async => editorContent);
          when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
            emailContent: anyNamed('emailContent'),
          )).thenAnswer((call) async => call.namedArguments[#emailContent] as String);
          composerController!
            ..currentEmailActionType = EmailActionType.editDraft
            ..composerArguments.value = ComposerArguments(
              emailActionType: EmailActionType.editDraft,
              presentationEmail: PresentationEmail(id: draftId),
            );
          Get.find<ComposerRestrictedDistributionSource>()
            ..setRestricted(composerController!.composerId, true)
            ..setRequired(composerController!.composerId, true);
          when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).thenAnswer((_) => Stream.value(Right(SaveEmailAsDraftsSuccess(draftId, null))));
          return context;
        }

        List<CreateEmailRequest> savedRequests() => verify(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
              createEmailRequest: captureAnyNamed('createEmailRequest'),
              cancelToken: anyNamed('cancelToken'),
            )).captured.cast<CreateEmailRequest>();

        testWidgets('SHOULD save the content and ask nothing on close WHEN nothing is typed during the save', (tester) async {
          final context = await openLockedDraft(tester);

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();

          expect(savedRequests().single.emailContent, 'typed before Save');
          expect(await baselineMatchesComposer(), isTrue);
        });

        testWidgets('SHOULD save or ask to save on close WHEN text is typed while the answered email is looked up', (tester) async {
          final context = await openLockedDraft(tester);
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pump();
          editorContent = 'typed before Save, and after';
          lookup.complete();
          await tester.pumpAndSettle();

          final isSaved = savedRequests().single.emailContent == editorContent;
          final asksOnClose = !await baselineMatchesComposer();
          expect(isSaved || asksOnClose, isTrue, reason: 'the text typed during the lookup is lost without a warning');
        });

        testWidgets('SHOULD still save WHEN the lookup of the answered email never ends', (tester) async {
          final context = await openLockedDraft(tester);
          final lookup = interactor.gate = Completer<void>();
          addTearDown(lookup.complete);

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pump(const Duration(minutes: 1));
          await tester.pumpAndSettle();

          expect(savedRequests(), hasLength(1));
        });

        testWidgets('SHOULD look up the answered email only once WHEN the draft is saved twice', (tester) async {
          final context = await openLockedDraft(tester);

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();
          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();

          expect(savedRequests(), hasLength(2));
          expect(interactor.requestedIds.where((id) => id == draftId), hasLength(1));
        });

        testWidgets('SHOULD block the composer with the saving dialog WHILE the answered email is looked up', (tester) async {
          final context = await openLockedDraft(tester);
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pump();

          expect(find.byType(SavingMessageDialogView), findsOneWidget);
          verifyNever(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          ));

          lookup.complete();
          await tester.pumpAndSettle();

          expect(find.byType(SavingMessageDialogView), findsNothing);
          expect(savedRequests(), hasLength(1));
        });

        testWidgets('SHOULD save nothing until the next Save WHEN the lookup is canceled', (tester) async {
          final context = await openLockedDraft(tester);
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pump();
          await tester.tap(find.text(AppLocalizations().cancel));
          await tester.pump();
          lookup.complete();
          await tester.pumpAndSettle();

          expect(find.byType(SavingMessageDialogView), findsNothing);
          verifyNever(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          ));

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();
          expect(savedRequests(), hasLength(1));
        });

        testWidgets('SHOULD save the text typed during the lookup WHEN the composer is closed with Save', (tester) async {
          final context = await openLockedDraft(tester);
          composerController!.isEmailBodyLoaded = true;
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickCloseComposer(context);
          await tester.pumpAndSettle();
          await tester.tap(find.text(AppLocalizations().save));
          await tester.pump();
          editorContent = 'typed before Save, and after';
          lookup.complete();
          await tester.pumpAndSettle();

          expect(savedRequests().single.emailContent, editorContent);
        });

        testWidgets('SHOULD save the draft restricted and locked', (tester) async {
          final context = await openLockedDraft(tester);

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pumpAndSettle();

          final request = savedRequests().single;
          expect(request.isRestrictedDistribution, isTrue);
          expect(request.isRestrictedDistributionRequired, isTrue);
        });

        testWidgets('SHOULD save nothing WHEN the composer closed with Save is gone during the lookup', (tester) async {
          final context = await openLockedDraft(tester);
          composerController!.isEmailBodyLoaded = true;
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickCloseComposer(context);
          await tester.pumpAndSettle();
          await tester.tap(find.text(AppLocalizations().save));
          await tester.pump();
          composerController!.onDelete.call();
          lookup.complete();
          await tester.pumpAndSettle();

          verifyNever(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          ));
        });

        testWidgets('SHOULD save nothing WHEN the composer is closed during the lookup', (tester) async {
          final context = await openLockedDraft(tester);
          final lookup = interactor.gate = Completer<void>();

          composerController!.handleClickSaveAsDraftsButton(context);
          await tester.pump();
          composerController!.onDelete.call();
          lookup.complete();
          await tester.pumpAndSettle();

          verifyNever(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          ));
        });
      });

      testWidgets(
        'SHOULD send a team email without me as Sender '
        'WHEN Send is clicked before my anonymous default loads',
        (tester) async {
          final context = await pumpSendContext(tester);
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          composerController!.handleClickSendButton(context);
          await tester.pump();
          await tester.pump();
          verifyNever(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          ));

          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          final request = verify(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
          )).captured.single as CreateEmailRequest;
          expect(request.sender, isNull);
        },
      );

      testWidgets(
        'SHOULD not send '
        'WHEN the composer closes while a team send waits for my anonymous default',
        (tester) async {
          final context = await pumpSendContext(tester);
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          composerController!.handleClickSendButton(context);
          await tester.pump();
          await tester.pump();
          await tester.pumpWidget(const SizedBox.shrink());

          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          verifyNever(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          ));
        },
      );

      testWidgets(
        'SHOULD still send a team email '
        'WHEN my settings never load after Send is clicked',
        (tester) async {
          final context = await pumpSendContext(tester);
          selectIdentity('team@domain.tld');
          pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          composerController!.handleClickSendButton(context);
          await tester.pump(const Duration(seconds: 9));
          verifyNever(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          ));

          await tester.pump(const Duration(seconds: 2));
          await tester.pump();

          final request = verify(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
          )).captured.single as CreateEmailRequest;
          expect(request.sender, isNotNull);
        },
      );

      testWidgets(
        'SHOULD not send '
        'WHEN Delete is tapped while a team send waits for my anonymous default',
        (tester) async {
          final context = await pumpSendContext(tester);
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          composerController!.handleClickSendButton(context);
          await tester.pump();
          await tester.pump();
          composerController!.handleClickDeleteComposer();
          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          verifyNever(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          ));
        },
      );

      testWidgets(
        'SHOULD keep Send locked '
        'WHEN the attachment reminder is confirmed while a team send waits for my anonymous default',
        (tester) async {
          final context = await pumpSendContext(tester);
          composerController!.subjectEmail.value = 'See the attached file';
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          final reminder = find.byKey(const Key('attachment_reminder_modal'));

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          expect(reminder, findsOneWidget);
          await tester.tap(find.descendant(
            of: reminder,
            matching: find.text(AppLocalizations.of(context).sendMessage),
          ).last);
          await tester.pumpAndSettle();

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          expect(reminder, findsNothing);

          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          verify(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          )).called(1);
        },
      );

      testWidgets(
        'SHOULD keep Send locked '
        'WHEN an empty subject is confirmed while a team send waits for my anonymous default',
        (tester) async {
          final context = await pumpSendContext(tester);
          composerController!.subjectEmail.value = '';
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          final sendAnyway = find.text(AppLocalizations.of(context).send_anyway);

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          expect(sendAnyway, findsOneWidget);
          await tester.tap(sendAnyway);
          await tester.pumpAndSettle();

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          expect(sendAnyway, findsNothing);

          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          verify(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
          )).called(1);
        },
      );

      testWidgets(
        'SHOULD send the subject and recipients read with the body '
        'WHEN they are edited while a team send waits for my anonymous default',
        (tester) async {
          final context = await pumpSendContext(tester);
          composerController!.subjectEmail.value = 'First subject';
          selectIdentity('team@domain.tld');
          final settings = pendingSettings();
          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          composerController!.setSubjectEmail('Edited subject');
          composerController!.listToEmailAddress.add(EmailAddress(null, 'late@domain.tld'));
          composerController!.listCcEmailAddress.add(EmailAddress(null, 'late-cc@domain.tld'));
          composerController!.listBccEmailAddress.add(EmailAddress(null, 'late-bcc@domain.tld'));
          composerController!.listReplyToEmailAddress.add(EmailAddress(null, 'late-reply@domain.tld'));
          settings.add(Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: true))));
          await settings.close();
          await tester.pumpAndSettle();

          final request = verify(mockCreateNewAndSendEmailInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
          )).captured.single as CreateEmailRequest;
          expect(request.subject, 'First subject');
          expect(
            [request.toRecipients, request.ccRecipients, request.bccRecipients, request.replyToRecipients],
            everyElement(isEmpty),
          );
        },
      );

      testWidgets(
        'SHOULD unlock Send '
        'WHEN the empty subject dialog is cancelled',
        (tester) async {
          final context = await pumpSendContext(tester);
          composerController!.subjectEmail.value = '';
          final sendAnyway = find.text(AppLocalizations.of(context).send_anyway);

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          await tester.tap(find.text(AppLocalizations.of(context).cancel));
          await tester.pumpAndSettle();
          expect(sendAnyway, findsNothing);

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();
          expect(sendAnyway, findsOneWidget);
        },
      );

      test(
        'SHOULD apply the anonymity default saved in Preferences '
        'WHEN the composer fetch of the server settings fails',
        () async {
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) async* {
            serverSettingsCache.store(
              DelegationFixtures.aliceAccountId,
              TMailServerSettingOptions(sendAnonymouslyAsTeam: true),
            );
            yield Left(GetServerSettingFailure(Exception('offline')));
          });

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
        },
      );

      test(
        'SHOULD apply the anonymity default saved in Preferences '
        'WHEN it is stored while the composer fetches the server settings',
        () async {
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) async* {
            serverSettingsCache.store(
              DelegationFixtures.aliceAccountId,
              TMailServerSettingOptions(sendAnonymouslyAsTeam: true),
            );
            yield Right(GetServerSettingSuccess(TMailServerSettingOptions(sendAnonymouslyAsTeam: false)));
          });

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.isSendingAnonymouslyByDefault, isTrue);
        },
      );

      test(
        'SHOULD apply the anonymity default but not the read-receipt preference '
        'WHEN an email is edited as new',
        () async {
          composerController!.currentEmailActionType = EmailActionType.editAsNewEmail;
          stubServerSettings(TMailServerSettingOptions(
            alwaysReadReceipts: true,
            sendAnonymouslyAsTeam: true,
          ));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.editAsNewEmail),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isTrue);
          expect(composerController!.hasRequestReadReceipt.value, isFalse);
        },
      );

      for (final actionType in [
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
      ]) {
        test(
          'SHOULD keep the restored anonymity and only remember my default '
          'WHEN the composer is restored by $actionType',
          () async {
            composerController!.currentEmailActionType = actionType;
            stubServerSettings(TMailServerSettingOptions(
              alwaysReadReceipts: true,
              sendAnonymouslyAsTeam: true,
            ));

            composerController!.setupEmailRequestReadReceiptFlag(
              ComposerArguments(
                emailActionType: actionType,
                hasRequestReadReceipt: false,
                isSendingAnonymously: false,
              ),
            );
            await pumpEventQueue();

            expect(composerController!.isSendingAnonymously.value, isFalse);
            expect(composerController!.hasRequestReadReceipt.value, isFalse);
            expect(composerController!.isSendingAnonymouslyByDefault, isTrue);
          },
        );
      }

      final queueCases = <({String name, String from, Set<EmailAddress>? sender, bool expected})>[
        (name: 'a team email queued without a Sender header', from: 'team@domain.tld', sender: null, expected: true),
        (name: 'a team email queued with a Sender header', from: 'team@domain.tld', sender: {EmailAddress('Alice', DelegationFixtures.aliceAddress)}, expected: false),
        (name: 'an own email queued without a Sender header', from: DelegationFixtures.aliceAddress, sender: null, expected: false),
      ];

      for (final testCase in queueCases) {
        test(
          'SHOULD ${testCase.expected ? '' : 'NOT '}send anonymously '
          'WHEN ${testCase.name} is edited',
          () async {
            final teamRoot = PresentationMailbox(
              MailboxId(Id('team-root')),
              namespace: Namespace('TeamMailbox[team@domain.tld]'),
            );
            mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
            addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
            composerController!.currentEmailActionType = EmailActionType.editSendingEmail;
            stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

            composerController!.setupEmailRequestReadReceiptFlag(
              ComposerArguments(
                emailActionType: EmailActionType.editSendingEmail,
                sendingEmail: SendingEmail(
                  sendingId: 'sending-id',
                  email: Email(from: {EmailAddress(null, testCase.from)}, sender: testCase.sender),
                  emailActionType: EmailActionType.compose,
                  createTime: DateTime(2026),
                ),
              ),
            );
            await pumpEventQueue();

            expect(composerController!.isSendingAnonymously.value, testCase.expected);
          },
        );
      }

      for (final actionType in [
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
      ]) {
        test(
          'SHOULD apply my anonymity default '
          'WHEN the composer restored by $actionType was cached without an anonymity choice',
          () async {
            composerController!.currentEmailActionType = actionType;
            stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

            composerController!.setupEmailRequestReadReceiptFlag(
              ComposerArguments(emailActionType: actionType, hasRequestReadReceipt: false),
            );
            await pumpEventQueue();

            expect(composerController!.isSendingAnonymously.value, isTrue);
            expect(composerController!.hasRequestReadReceipt.value, isFalse);
          },
        );
      }

      test(
        'SHOULD keep a newer cached entry '
        'WHEN it is stored while the composer fetches the server settings',
        () async {
          final saved = TMailServerSettingOptions(alwaysReadReceipts: true);
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer((_) async* {
            serverSettingsCache.store(DelegationFixtures.aliceAccountId, saved);
            yield Right(GetServerSettingSuccess(TMailServerSettingOptions(alwaysReadReceipts: false)));
          });

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(serverSettingsCache.freshOptionsOf(DelegationFixtures.aliceAccountId), saved);
        },
      );

      test(
        'SHOULD NOT change the draft anonymity '
        'WHEN a draft is edited',
        () async {
          composerController!.currentEmailActionType = EmailActionType.editDraft;
          composerController!.isSendingAnonymously.value = false;
          stubServerSettings(TMailServerSettingOptions(sendAnonymouslyAsTeam: true));

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.editDraft),
          );
          await pumpEventQueue();

          expect(composerController!.isSendingAnonymously.value, isFalse);
        },
      );

      test(
        'SHOULD call getServerSettingInteractor with Alice accountId and follow the setting '
        'WHEN my own account is shown',
        () async {
          mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
              ShownAccountCapabilities.of(
            ActiveAccount.personal(DelegationFixtures.session()),
          );
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer(
            (_) => Stream.fromIterable([
              Right(GettingServerSetting()),
              Right(GetServerSettingSuccess(
                TMailServerSettingOptions(alwaysReadReceipts: true),
              )),
            ]),
          );

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          verify(mockGetServerSettingInteractor.execute(DelegationFixtures.aliceAccountId))
              .called(1);
          expect(composerController!.hasRequestReadReceipt.value, isTrue);
        },
      );

      test(
        'SHOULD NOT call getServerSettingInteractor and follow the cached setting '
        'WHEN fresh server settings of my account are cached',
        () async {
          serverSettingsCache.store(
            DelegationFixtures.aliceAccountId,
            TMailServerSettingOptions(alwaysReadReceipts: true),
          );

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          verifyNever(mockGetServerSettingInteractor.execute(any));
          expect(composerController!.hasRequestReadReceipt.value, isTrue);
        },
      );

      test(
        'SHOULD cache the fetched server settings '
        'WHEN nothing is cached for my account',
        () async {
          final fetched = TMailServerSettingOptions(alwaysReadReceipts: true);
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer(
            (_) => Stream.value(Right(GetServerSettingSuccess(fetched))),
          );

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(
            serverSettingsCache.freshOptionsOf(DelegationFixtures.aliceAccountId),
            fetched,
          );
        },
      );

      test(
        'SHOULD NOT cache anything and keep hasRequestReadReceipt false '
        'WHEN the server settings fetch fails',
        () async {
          when(mockGetServerSettingInteractor.execute(any)).thenAnswer(
            (_) => Stream.value(Left(GetServerSettingFailure(StateError('failed')))),
          );

          composerController!.setupEmailRequestReadReceiptFlag(
            ComposerArguments(emailActionType: EmailActionType.compose),
          );
          await pumpEventQueue();

          expect(
            serverSettingsCache.freshOptionsOf(DelegationFixtures.aliceAccountId),
            isNull,
          );
          expect(composerController!.hasRequestReadReceipt.value, isFalse);
        },
      );
    });

    group('team mailbox sender:', () {
      final teamIdentity = Identity(
        id: IdentityId(Id('team-identity')),
        name: 'Team',
        email: 'team@domain.tld',
      );
      final ownIdentity = Identity(
        id: IdentityId(Id('own-identity')),
        name: 'Alice Writer',
        email: DelegationFixtures.aliceAddress,
      );
      final teamRoot = PresentationMailbox(
        MailboxId(Id('team-root')),
        namespace: Namespace('TeamMailbox[team@domain.tld]'),
      );

      setUp(() {
        mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
        composerController!.listFromIdentities.value = [teamIdentity, ownIdentity];
        composerController!.isSendingAnonymously.value = false;
        composerController!.isSendingAnonymouslyByDefault = false;
      });

      tearDown(() {
        mockMailboxDashBoardController.mailboxesOverride = {};
        composerController!.listFromIdentities.clear();
        composerController!.identitySelected.value = null;
      });

      test('SHOULD name the signed-in user with the name of their own identity WHEN a team identity is selected', () {
        composerController!.identitySelected.value = teamIdentity;

        expect(
          composerController!.teamMailboxSender,
          {EmailAddress('Alice Writer', DelegationFixtures.aliceAddress)},
        );
      });

      test('SHOULD name the signed-in user without a name WHEN they have no own identity', () {
        composerController!.listFromIdentities.value = [teamIdentity];
        composerController!.identitySelected.value = teamIdentity;

        expect(
          composerController!.teamMailboxSender,
          {EmailAddress(null, DelegationFixtures.aliceAddress)},
        );
      });

      test('SHOULD name the address of the own account WHEN the username is not an address', () {
        mockMailboxDashBoardController.currentSession = DelegationFixtures.session(username: 'alice');
        addTearDown(() => mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession);
        composerController!.identitySelected.value = teamIdentity;

        expect(
          composerController!.teamMailboxSender,
          {EmailAddress('Alice Writer', DelegationFixtures.aliceAddress)},
        );
      });

      test('SHOULD name the signed-in user without a name WHEN the own identity name only repeats the address', () {
        composerController!.listFromIdentities.value = [
          teamIdentity,
          Identity(id: IdentityId(Id('own-identity')), name: DelegationFixtures.aliceAddress.toUpperCase(), email: DelegationFixtures.aliceAddress),
        ];
        composerController!.identitySelected.value = teamIdentity;

        expect(
          composerController!.teamMailboxSender,
          {EmailAddress(null, DelegationFixtures.aliceAddress)},
        );
      });

      test('SHOULD NOT name a sender WHEN the team identity sends anonymously', () {
        composerController!.identitySelected.value = teamIdentity;
        composerController!.toggleSendAnonymously();

        expect(composerController!.isSentByShown, isFalse);
        expect(composerController!.teamMailboxSender, isNull);
      });

      test('SHOULD NOT name a sender WHEN the user sends from their own identity', () {
        composerController!.identitySelected.value = ownIdentity;

        expect(composerController!.isTeamIdentitySelected, isFalse);
        expect(composerController!.teamMailboxSender, isNull);
      });

      test('SHOULD offer sending anonymously WHEN a team identity is selected', () {
        composerController!.identitySelected.value = teamIdentity;

        expect(
          composerController!.contextMenuActionTypes,
          ComposerActionType.values.where((actionType) =>
              actionType != ComposerActionType.sendOnBehalf &&
              actionType != ComposerActionType.restrictedDistribution),
        );
      });

      test('SHOULD NOT offer sending anonymously WHEN an own identity is selected', () {
        composerController!.identitySelected.value = ownIdentity;

        expect(
          composerController!.contextMenuActionTypes,
          ComposerActionType.values.where((actionType) =>
              actionType != ComposerActionType.sendAnonymously &&
              actionType != ComposerActionType.sendOnBehalf &&
              actionType != ComposerActionType.restrictedDistribution),
        );
      });

      test('SHOULD show the From row WHEN a team identity is selected while From is collapsed', () {
        composerController!.fromRecipientState.value = PrefixRecipientState.disabled;
        composerController!.identitySelected.value = teamIdentity;

        expect(composerController!.fromRowState, PrefixRecipientState.enabled);
      });

      test('SHOULD show the From row WHEN writing from a delegated mailbox while From is collapsed', () {
        mockMailboxDashBoardController.currentSession = DelegationFixtures.session();
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        addTearDown(() {
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountIdOverride = null;
        });
        composerController!.fromRecipientState.value = PrefixRecipientState.disabled;
        composerController!.identitySelected.value = ownIdentity;

        expect(composerController!.fromRowState, PrefixRecipientState.enabled);
      });

      test('SHOULD keep the From row collapsed WHEN an own identity is selected', () {
        composerController!.fromRecipientState.value = PrefixRecipientState.disabled;
        composerController!.identitySelected.value = ownIdentity;

        expect(composerController!.fromRowState, PrefixRecipientState.disabled);
      });

      test('SHOULD put the sender into the email request WHEN a team identity is selected', () async {
        composerController!.identitySelected.value = teamIdentity;
        composerController!.composerArguments.value =
            ComposerArguments(emailActionType: EmailActionType.compose);
        composerController!.currentEmailActionType = EmailActionType.compose;
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => '');
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockUploadController.mapInlineAttachments).thenReturn({});

        final request = await composerController!.buildCreateEmailRequestForAutoSave(htmlContent: '<p>body</p>');

        expect(request?.sender, {EmailAddress('Alice Writer', DelegationFixtures.aliceAddress)});
      });

      test('SHOULD restore my anonymity default WHEN the user picks another identity', () async {
        composerController!.isSendingAnonymouslyByDefault = true;
        composerController!.identitySelected.value = teamIdentity;
        composerController!.isSendingAnonymously.value = false;

        await composerController!.onChangeIdentity(null);

        expect(composerController!.isSendingAnonymously.value, isTrue);
      });
    });

    group('sending in a delegated mailbox:', () {
      final ownIdentity = Identity(
        id: IdentityId(Id('own-identity')),
        name: 'Alice Writer',
        email: DelegationFixtures.aliceAddress,
      );
      final bobIdentity = Identity(
        id: IdentityId(Id('bob-identity')),
        name: 'Bob',
        email: DelegationFixtures.bobAddress,
      );
      final aliceWriter = EmailAddress('Alice Writer', DelegationFixtures.aliceAddress);
      const sendOnBehalfKey = 'send_on_behalf:${DelegationFixtures.aliceAddress}:${DelegationFixtures.bobAddress}';
      late FakeDelegatedAccountRepository delegatedAccounts;
      late ProviderContainer container;
      late SharedPreferences preferences;

      Future<void> showBob({bool sendAsSupported = true, Map<String, bool> preferenceValues = const {}}) async {
        mockMailboxDashBoardController.currentSession = DelegationFixtures.withSendAs(DelegationFixtures.session(), supported: sendAsSupported);
        mockMailboxDashBoardController.shownAccountIdOverride = DelegationFixtures.bobAccountId;
        for (final entry in preferenceValues.entries) {
          await preferences.setBool(entry.key, entry.value);
        }
      }

      DelegatedAccount bobDelegation({bool? sendAs}) => DelegatedAccount(
            id: Id('bob-delegation'),
            username: DelegationFixtures.bobAddress,
            sendAs: sendAs,
          );

      ActiveAccount bobMailbox() => composerController!.sendRightMailbox!;

      // What the composer view does once mounted.
      Future<void> listenToSendMode() async {
        container.listen(
          delegatedSendModeProvider(bobMailbox()),
          (_, mode) => composerController!.applyDelegatedSendMode(mode),
          fireImmediately: true,
        );
        await pumpEventQueue();
      }

      Future<void> answerDelegations(List<DelegatedAccount> accounts) async {
        await listenToSendMode();
        delegatedAccounts.pendingLoads.single.complete(accounts);
        await pumpEventQueue();
      }

      setUp(() async {
        delegatedAccounts = FakeDelegatedAccountRepository();
        SharedPreferences.setMockInitialValues({});
        preferences = await SharedPreferences.getInstance();
        container = ProviderContainer.test(overrides: [
          getDelegatedAccountsInteractorProvider.overrideWithValue(GetDelegatedAccountsInteractor(delegatedAccounts)),
          sharedPreferencesProvider.overrideWithValue(preferences),
        ]);
        // Identities land in the same container the Sent-by name is read from, as in the app.
        Get.delete<AccountIdentitiesSource>(force: true);
        Get.put<AccountIdentitiesSource>(RiverpodAccountIdentitiesSource(container));
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess([ownIdentity], null))),
        );
        composerController!.identitySelected.value = bobIdentity;
        addTearDown(() {
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountIdOverride = null;
          for (final load in delegatedAccounts.pendingLoads) {
            if (!load.isCompleted) load.complete([]);
          }
        });
      });

      test('SHOULD send as myself WHEN my own mailbox is shown', () async {
        mockMailboxDashBoardController.currentSession = DelegationFixtures.withSendAs(DelegationFixtures.session());

        composerController!.setupDelegateSendRight();

        expect(composerController!.sendRightMailbox, isNull);
        expect(composerController!.delegatedSendRight, isNull);
        expect(composerController!.isSendingOnBehalf, isFalse);
        expect(composerController!.canChooseSendOnBehalf, isFalse);
      });

      test('SHOULD follow the mailbox a restored draft was saved in WHEN another mailbox is shown', () async {
        await showBob();

        composerController!.setupDelegateSendRight(DelegationFixtures.carolAccountId);

        expect(
          composerController!.sendRightMailbox,
          ActiveAccount.delegated(mockMailboxDashBoardController.sessionCurrent!, DelegationFixtures.carolAccountId),
        );
      });

      testWidgets('SHOULD know the draft\'s mailbox before the first frame WHEN a web composer opens a draft saved in it', (tester) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        mockMailboxDashBoardController.currentSession = DelegationFixtures.withSendAs(DelegationFixtures.session());
        final draftComposer = createComposerController(
          composerId: 'draft-composer',
          arguments: ComposerArguments(accountId: DelegationFixtures.bobAccountId),
        );
        addTearDown(() => Get.delete<ComposerController>(tag: 'draft-composer', force: true));
        when(mockUploadController.uploadInlineViewState).thenReturn(Rx(Right(UIState.idle)));
        when(mockUploadController.listUploadAttachments).thenReturn(RxList<UploadFileState>());

        Get.put(draftComposer, tag: 'draft-composer');

        expect(
          draftComposer.sendRightMailbox,
          ActiveAccount.delegated(mockMailboxDashBoardController.sessionCurrent!, DelegationFixtures.bobAccountId),
        );
        // Runs inside this test the onReady that GetX schedules for the next frame.
        await tester.pump();
      });

      test('SHOULD send as the owner without asking WHEN the server cannot limit delegates', () async {
        await showBob(sendAsSupported: false);

        composerController!.setupDelegateSendRight();

        expect(composerController!.sendRightMailbox, isNull);
        expect(composerController!.composerSender, isNull);
        expect(composerController!.canChooseSendOnBehalf, isFalse);
      });

      test('SHOULD NOT name a sender while what the owner allows is still loading', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await listenToSendMode();

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.pending);
        expect(composerController!.isSendingOnBehalf, isFalse);
        expect(composerController!.canChooseSendOnBehalf, isFalse);
        expect(composerController!.composerSender, isNull);
      });

      test('SHOULD offer the choice and send as the owner WHEN the owner lets me send as them', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: true)]);

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.choosable);
        expect(composerController!.canChooseSendOnBehalf, isTrue);
        expect(composerController!.isSendingOnBehalf, isFalse);
        expect(composerController!.composerSender, isNull);
      });

      test('SHOULD send as the owner WHEN the server leaves sendAs out', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation()]);

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.choosable);
      });

      test('SHOULD name me as Sender with my own identity name WHEN the owner allows only on-behalf', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: false)]);

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.onBehalfOnly);
        expect(composerController!.canChooseSendOnBehalf, isFalse);
        expect(composerController!.isSendingOnBehalf, isTrue);
        expect(composerController!.composerSender, {aliceWriter});
      });

      test('SHOULD NOT name a Sender WHEN the owner allows only on-behalf and no address of mine is known', () async {
        await showBob();
        mockMailboxDashBoardController.currentSession = DelegationFixtures.withSendAs(DelegationFixtures.sessionWithoutMyAddress());
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: false)]);

        expect(composerController!.isSendingOnBehalf, isTrue);
        expect(composerController!.composerSender, isNull);
      });

      test('SHOULD put me as Sender into the email request WHEN the owner allows only on-behalf', () async {
        await showBob();
        composerController!.setupDelegateSendRight();
        await answerDelegations([bobDelegation(sendAs: false)]);
        composerController!.composerArguments.value = ComposerArguments(emailActionType: EmailActionType.compose);
        composerController!.currentEmailActionType = EmailActionType.compose;
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => '');
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockUploadController.mapInlineAttachments).thenReturn({});

        final request = await composerController!.buildCreateEmailRequestForAutoSave(htmlContent: '<p>body</p>');

        expect(request?.sender, {aliceWriter});
      });

      test('SHOULD find the owner whatever the case of the address', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([
          DelegatedAccount(id: Id('bob-delegation'), username: DelegationFixtures.bobAddress.toUpperCase(), sendAs: false),
        ]);

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.onBehalfOnly);
      });

      test('SHOULD send as the owner WHEN the owner is not in my delegations', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([
          DelegatedAccount(id: Id('carol-delegation'), username: DelegationFixtures.carolAddress, sendAs: false),
        ]);

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.asOwner);
        expect(composerController!.canChooseSendOnBehalf, isFalse);
        expect(composerController!.composerSender, isNull);
      });

      test('SHOULD keep waiting for the owner\'s rule WHEN a failed read of my delegations is retried', () async {
        await showBob();
        composerController!.setupDelegateSendRight();

        await listenToSendMode();
        delegatedAccounts.pendingLoads.single.completeError(Exception('boom'));
        await pumpEventQueue();

        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.pending);
        expect(composerController!.isSendingOnBehalf, isFalse);
      });

      test('SHOULD let me choose again WHEN a retried read of my delegations succeeds', () async {
        await showBob();
        composerController!.setupDelegateSendRight();
        await listenToSendMode();
        delegatedAccounts.pendingLoads.single.completeError(Exception('boom'));
        await pumpEventQueue();
        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.pending);

        // The provider's own retry runs on a real backoff timer, so wait for the second read rather than a fixed time.
        await Future.doWhile(() async {
          await Future<void>.delayed(Duration.zero);
          return delegatedAccounts.pendingLoads.length < 2;
        }).timeout(const Duration(seconds: 5)); // well above the first 200 ms backoff
        delegatedAccounts.pendingLoads.last.complete([bobDelegation(sendAs: true)]);
        await pumpEventQueue();

        expect(delegatedAccounts.pendingLoads, hasLength(2));
        expect(composerController!.delegatedSendMode?.right, DelegateSendRight.choosable);
      });

      test('SHOULD NOT touch a closed composer WHEN my delegations load after it closed', () async {
        await showBob();
        composerController!.setupDelegateSendRight();
        composerController!.onDelete();

        await answerDelegations([bobDelegation(sendAs: true)]);

        expect(composerController!.delegatedSendMode, isNull);
      });

      test('SHOULD name me without a name WHEN I have no own identity', () async {
        when(mockGetAllIdentitiesInteractor.execute(any, AccountFixtures.aliceAccountId))
            .thenAnswer((_) => Stream.value(Left(GetAllIdentitiesFailure(Exception('boom')))));
        await showBob();
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: false)]);

        expect(composerController!.composerSender, {EmailAddress(null, DelegationFixtures.aliceAddress)});
      });

      test('SHOULD restore my last choice to send on behalf of this owner', () async {
        await showBob(preferenceValues: {sendOnBehalfKey: true});
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: true)]);

        expect(composerController!.isSendOnBehalfChosen, isTrue);
        expect(composerController!.isSendingOnBehalf, isTrue);
        expect(composerController!.composerSender, {aliceWriter});
      });

      test('SHOULD NOT apply a choice made for another owner', () async {
        await showBob(preferenceValues: {
          'send_on_behalf:${DelegationFixtures.aliceAddress}:${DelegationFixtures.carolAddress}': true,
        });
        composerController!.setupDelegateSendRight();

        await answerDelegations([bobDelegation(sendAs: true)]);

        expect(composerController!.isSendOnBehalfChosen, isFalse);
        expect(composerController!.isSendingOnBehalf, isFalse);
      });

      test('SHOULD follow at once a choice made in another composer', () async {
        await showBob();
        composerController!.setupDelegateSendRight();
        await answerDelegations([bobDelegation(sendAs: true)]);

        await container.read(sendOnBehalfChoiceOf(bobMailbox()).notifier).toggle();
        await pumpEventQueue();

        expect(composerController!.isSendingOnBehalf, isTrue);
        expect(composerController!.composerSender, {aliceWriter});
      });

      group('waitForDelegateSendRight:', () {
        test('SHOULD return at once WHEN nothing is loading', () async {
          var ready = false;
          unawaited(composerController!.waitForDelegateSendRight().then((_) => ready = true));
          await pumpEventQueue();

          expect(ready, isTrue);
          expect(composerController!.delegatedSendMode, isNull);
        });

        test('SHOULD wait until what the owner allows is known', () async {
          await showBob();
          composerController!.setupDelegateSendRight();
          await listenToSendMode();
          var ready = false;
          unawaited(composerController!.waitForDelegateSendRight().then((_) => ready = true));
          await pumpEventQueue();
          expect(ready, isFalse);

          delegatedAccounts.pendingLoads.single.complete([bobDelegation(sendAs: true)]);
          await pumpEventQueue();

          expect(ready, isTrue);
          expect(composerController!.delegatedSendMode?.right, DelegateSendRight.choosable);
        });

        test('SHOULD return at once WHEN what the owner allows is already known', () async {
          await showBob();
          composerController!.setupDelegateSendRight();
          await answerDelegations([bobDelegation(sendAs: true)]);
          var ready = false;

          unawaited(composerController!.waitForDelegateSendRight().then((_) => ready = true));
          await pumpEventQueue();

          expect(ready, isTrue);
        });

        test('SHOULD send on behalf as the bare signed-in user WHEN the read never ends', () async {
          await showBob();
          fakeAsync((async) {
            composerController!.setupDelegateSendRight();
            var ready = false;
            unawaited(composerController!.waitForDelegateSendRight().then((_) => ready = true));

            // One second short of the composer's 10 s wait for the owner's rule, then the last second.
            async.elapse(const Duration(seconds: 9));
            expect(ready, isFalse);
            async.elapse(const Duration(seconds: 1));

            expect(ready, isTrue);
            expect(composerController!.delegatedSendMode, DelegatedSendMode(
              right: DelegateSendRight.onBehalfOnly,
              isOnBehalfChosen: false,
              writer: EmailAddress(null, DelegationFixtures.aliceAddress),
            ));
          });
        });

        test('SHOULD wait once for both rules WHEN neither the owner\'s rule nor the team default ever loads', () async {
          await showBob();
          final teamRoot = PresentationMailbox(MailboxId(Id('team-root')), namespace: Namespace('TeamMailbox[team@domain.tld]'));
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() {
            mockMailboxDashBoardController.mailboxesOverride = {};
            composerController!.anonymityDefaultLoading = null;
          });
          composerController!.identitySelected.value = Identity(id: IdentityId(Id('team-identity')), email: 'team@domain.tld');
          composerController!.isSendingAnonymouslyByDefault = null;
          composerController!.anonymityDefaultLoading = Completer<void>().future;
          fakeAsync((async) {
            composerController!.setupDelegateSendRight();
            var ready = false;
            unawaited(composerController!.waitForSendRules().then((_) => ready = true));

            // Both waits are 10 s: one second short of that, then the last second, never 20 s in a row.
            async.elapse(const Duration(seconds: 9));
            expect(ready, isFalse);
            async.elapse(const Duration(seconds: 1));

            expect(ready, isTrue);
            expect(composerController!.delegatedSendMode?.right, DelegateSendRight.onBehalfOnly);
          });
        });

        test('SHOULD keep my name and choice WHEN the read never ends after it started', () async {
          await showBob();
          fakeAsync((async) {
            composerController!.setupDelegateSendRight();
            composerController!.applyDelegatedSendMode(DelegatedSendMode(
              right: DelegateSendRight.pending,
              isOnBehalfChosen: true,
              writer: aliceWriter,
            ));
            unawaited(composerController!.waitForDelegateSendRight());

            // The composer's whole 10 s wait for the owner's rule.
            async.elapse(const Duration(seconds: 10));

            expect(composerController!.delegatedSendMode, DelegatedSendMode(
              right: DelegateSendRight.onBehalfOnly,
              isOnBehalfChosen: true,
              writer: aliceWriter,
            ));
          });
        });
      });

      group('the Sender of what I send:', () {
        Future<void> loadSendAs(WidgetTester tester, {required bool sendAs}) => tester.runAsync(() async {
              await answerDelegations([bobDelegation(sendAs: sendAs)]);
            });

        Future<BuildContext> pumpBobSendContext(WidgetTester tester) async {
          await tester.runAsync(showBob);
          // Bob's mailbox lets me submit, else the send stops before reading the owner's rule.
          mockMailboxDashBoardController.currentSession =
              DelegationFixtures.withSendAs(DelegationFixtures.sessionWithBobCapabilities({CapabilityIdentifier.jmapMail, CapabilityIdentifier.jmapSubmission}));
          composerController!.setupDelegateSendRight();
          final context = await pumpSendContext(tester, providerContainer: container);
          composerController!.setupEmailRequestReadReceiptFlag(ComposerArguments(emailActionType: EmailActionType.compose));
          return context;
        }

        CreateEmailRequest sentRequest() => verify(mockCreateNewAndSendEmailInteractor.execute(
              createEmailRequest: captureAnyNamed('createEmailRequest'),
            )).captured.single as CreateEmailRequest;

        testWidgets('SHOULD name me as Sender WHEN the owner allows only on-behalf', (tester) async {
          final context = await pumpBobSendContext(tester);
          await loadSendAs(tester, sendAs: false);

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();

          expect(sentRequest().sender, {aliceWriter});
        });

        testWidgets('SHOULD wait for the owner\'s rule, then name me as Sender WHEN Send is clicked before it loads', (tester) async {
          final context = await pumpBobSendContext(tester);
          await tester.runAsync(listenToSendMode);

          composerController!.handleClickSendButton(context);
          await tester.pump();
          await tester.pump();
          verifyNever(mockCreateNewAndSendEmailInteractor.execute(createEmailRequest: anyNamed('createEmailRequest')));

          await tester.runAsync(() async {
            delegatedAccounts.pendingLoads.single.complete([bobDelegation(sendAs: false)]);
            await pumpEventQueue();
          });
          await tester.pumpAndSettle();

          expect(sentRequest().sender, {aliceWriter});
        });

        testWidgets('SHOULD leave out the Sender WHEN the owner lets me send as them', (tester) async {
          final context = await pumpBobSendContext(tester);
          await loadSendAs(tester, sendAs: true);

          composerController!.handleClickSendButton(context);
          await tester.pumpAndSettle();

          expect(sentRequest().sender, isNull);
        });

        testWidgets('SHOULD name me as Sender in the saved draft WHEN the owner allows only on-behalf', (tester) async {
          final context = await pumpBobSendContext(tester);
          await loadSendAs(tester, sendAs: false);
          final save = StreamController<Either<Failure, Success>>();
          addTearDown(save.close);
          when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).thenAnswer((_) => save.stream);

          composerController!.handleClickSaveAsDraftsButton(context);
          // The saving dialog spins until the save answers, so frames are pumped one by one.
          await tester.pump();
          await tester.pump();

          final request = verify(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).captured.single as CreateEmailRequest;
          expect(request.sender, {aliceWriter});
        });

        testWidgets('SHOULD leave the Sender out of the saved draft WHEN I send on behalf anonymously from a team identity', (tester) async {
          final teamRoot = PresentationMailbox(
            MailboxId(Id('team-root')),
            namespace: Namespace('TeamMailbox[${DelegationFixtures.bobAddress}]'),
          );
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
          final context = await pumpBobSendContext(tester);
          await loadSendAs(tester, sendAs: false);
          composerController!.identitySelected.value = Identity(email: DelegationFixtures.bobAddress);
          composerController!.toggleSendAnonymously();
          final save = StreamController<Either<Failure, Success>>();
          addTearDown(save.close);
          when(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: anyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).thenAnswer((_) => save.stream);

          composerController!.handleClickSaveAsDraftsButton(context);
          // The saving dialog spins until the save answers, so frames are pumped one by one.
          await tester.pump();
          await tester.pump();

          final request = verify(mockCreateNewAndSaveEmailToDraftsInteractor.execute(
            createEmailRequest: captureAnyNamed('createEmailRequest'),
            cancelToken: anyNamed('cancelToken'),
          )).captured.single as CreateEmailRequest;
          expect(request.sender, isNull);
          expect(composerController!.composerSender, {aliceWriter});
        });
      });

      group('toggleSendOnBehalf:', () {
        Future<BuildContext> pumpContext(WidgetTester tester) async {
          late BuildContext capturedContext;
          await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
            providerContainer: container,
            child: Builder(builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            }),
          ));
          await tester.pump();
          return capturedContext;
        }

        Future<void> loadSendAs(WidgetTester tester, {required bool sendAs, Map<String, bool> preferenceValues = const {}}) async {
          await tester.runAsync(() async {
            await showBob(preferenceValues: preferenceValues);
            composerController!.setupDelegateSendRight();
            await answerDelegations([bobDelegation(sendAs: sendAs)]);
          });
        }

        testWidgets('SHOULD send on behalf, remember it and tell me WHEN I turn it on', (tester) async {
          await loadSendAs(tester, sendAs: true);
          final context = await pumpContext(tester);

          composerController!.toggleSendOnBehalf(context);
          await tester.pump();

          expect(composerController!.isSendingOnBehalf, isTrue);
          expect(preferences.getBool(sendOnBehalfKey), isTrue);
          final message = verify(mockAppToast.showToastSuccessMessage(any, captureAny)).captured.single;
          expect(message, AppLocalizations.of(context).sendOnBehalfEnabled);
        });

        testWidgets('SHOULD send as the owner, forget it and tell me WHEN I turn it off', (tester) async {
          await loadSendAs(tester, sendAs: true, preferenceValues: {sendOnBehalfKey: true});
          final context = await pumpContext(tester);

          composerController!.toggleSendOnBehalf(context);
          await tester.pump();

          expect(composerController!.isSendingOnBehalf, isFalse);
          expect(preferences.containsKey(sendOnBehalfKey), isFalse);
          final message = verify(mockAppToast.showToastSuccessMessage(any, captureAny)).captured.single;
          expect(message, AppLocalizations.of(context).sendOnBehalfDisabled);
        });

        testWidgets('SHOULD turn it on from the More menu', (tester) async {
          await loadSendAs(tester, sendAs: true);
          final context = await pumpContext(tester);

          unawaited(composerController!.handleOpenContextMenu(context, RelativeRect.fill));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ComposerActionType.sendOnBehalf.getContextMenuItemKey()));
          await tester.pumpAndSettle();

          expect(composerController!.isSendingOnBehalf, isTrue);
          expect(preferences.getBool(sendOnBehalfKey), isTrue);
        }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

        testWidgets('SHOULD tick it in the More menu WHEN chosen, and turn it off from there', (tester) async {
          await loadSendAs(tester, sendAs: true, preferenceValues: {sendOnBehalfKey: true});
          final context = await pumpContext(tester);

          unawaited(composerController!.handleOpenContextMenu(context, RelativeRect.fill));
          await tester.pumpAndSettle();
          final item = find.byKey(ComposerActionType.sendOnBehalf.getContextMenuItemKey());
          final menuAction = tester.widget<PopupMenuItemActionWidget>(item).menuAction as PopupMenuItemComposerTypeAction;
          expect(menuAction.selectedActions, [ComposerActionType.sendOnBehalf]);

          await tester.tap(item);
          await tester.pumpAndSettle();

          expect(composerController!.isSendingOnBehalf, isFalse);
          expect(preferences.containsKey(sendOnBehalfKey), isFalse);
        }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

        testWidgets('SHOULD do nothing WHEN the owner allows only on-behalf', (tester) async {
          await loadSendAs(tester, sendAs: false);
          final context = await pumpContext(tester);

          composerController!.toggleSendOnBehalf(context);
          await tester.pump();

          expect(composerController!.isSendOnBehalfChosen, isFalse);
          expect(preferences.containsKey(sendOnBehalfKey), isFalse);
          verifyNever(mockAppToast.showToastSuccessMessage(any, any));
        });

        testWidgets('SHOULD do nothing WHEN the composer no longer follows a delegated mailbox', (tester) async {
          await loadSendAs(tester, sendAs: true);
          final context = await pumpContext(tester);
          composerController!.delegatedSendRight = null;

          composerController!.toggleSendOnBehalf(context);
          await tester.pump();

          expect(preferences.containsKey(sendOnBehalfKey), isFalse);
          verifyNever(mockAppToast.showToastSuccessMessage(any, any));
        });
      });

      group('web composer view:', () {
        Future<void> pumpComposerView(WidgetTester tester, {required bool sendAs, required Size size}) async {
          await tester.runAsync(() async {
            PlatformInfo.isTestingForWeb = true;
            mockMailboxDashBoardController.currentComposerManager = _MockComposerManager();
            addTearDown(() {
              PlatformInfo.isTestingForWeb = false;
              mockMailboxDashBoardController.currentComposerManager = null;
            });
            InAppWebViewPlatform.instance = MockWebViewPlatform();
            when(mockUploadController.uploadInlineViewState).thenReturn(Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(RxList<UploadFileState>());
            Get.put(composerController!);
            composerController!.richTextWebController = mockRichTextWebController;
            composerController!.setTextEditorWeb('<p>body</p>');
            composerController!.composerArguments.value = ComposerArguments();
            await showBob();
            composerController!.setupDelegateSendRight();
            await answerDelegations([bobDelegation(sendAs: sendAs)]);
          });
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(child: const Stack(children: [ComposerView()]), providerContainer: container),
            logicalSize: size,
          );
          await tester.pump();
        }

        Future<void> unmount(WidgetTester tester) async {
          await tester.pumpWidget(const SizedBox.shrink());
          // Outlasts the 500 ms contact permission check the composer schedules once ready.
          await tester.pump(const Duration(milliseconds: 500));
        }

        SentByComposerWidget sentByRow(WidgetTester tester) =>
            tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget));

        const sizes = {'mobile': Size(400, 800), 'tablet': Size(1024, 768), 'desktop': Size(1440, 900)};

        for (final entry in sizes.entries) {
          testWidgets('SHOULD show me as Sent by without a hide button WHEN the owner allows only on-behalf, on ${entry.key}', (tester) async {
            addTearDown(() => WidgetFixtures.resetResponsive(tester));
            await pumpComposerView(tester, sendAs: false, size: entry.value);

            expect(sentByRow(tester).sender, aliceWriter);
            expect(sentByRow(tester).onSendAnonymously, isNull);
            expect(sentByRow(tester).isLocked, isTrue);

            await unmount(tester);
          });

          testWidgets('SHOULD send on behalf from More and show Sent by WHEN the owner lets me choose, on ${entry.key}', (tester) async {
            addTearDown(() => WidgetFixtures.resetResponsive(tester));
            await pumpComposerView(tester, sendAs: true, size: entry.value);
            expect(find.byType(SentByComposerWidget), findsNothing);

            final bottomBarMore = find.byKey(const Key(UiKeys.composerMoreButton));
            await tester.tap(bottomBarMore.evaluate().isNotEmpty ? bottomBarMore : find.byType(PopupMenuOverlayWidget));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key(UiKeys.sendOnBehalfPopupItem)));
            await tester.pumpAndSettle();

            expect(composerController!.isSendingOnBehalf, isTrue);
            expect(sentByRow(tester).sender, aliceWriter);
            expect(sentByRow(tester).isLocked, isFalse);

            await unmount(tester);
          });
        }

        testWidgets('SHOULD offer to hide me WHEN I send as the owner with a team identity', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          final teamRoot = PresentationMailbox(
            MailboxId(Id('team-root')),
            namespace: Namespace('TeamMailbox[${DelegationFixtures.bobAddress}]'),
          );
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
          await pumpComposerView(tester, sendAs: true, size: sizes['desktop']!);

          expect(composerController!.isSendingOnBehalf, isFalse);
          expect(sentByRow(tester).isLocked, isTrue);
          sentByRow(tester).onSendAnonymously!();
          expect(composerController!.isSendingAnonymously.value, isTrue);

          await unmount(tester);
        });
      });

      group('mobile app composer view on a tablet:', () {
        // Without [sendAs], the read is left to the view.
        Future<void> pumpComposerView(WidgetTester tester, {bool? sendAs, Size size = const Size(1024, 768)}) async {
          const keyboardVisibility = EventChannel('flutter_keyboard_visibility');
          final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockStreamHandler(keyboardVisibility, MockStreamHandler.inline(onListen: (_, __) {}));
          addTearDown(() => messenger.setMockStreamHandler(keyboardVisibility, null));
          await tester.runAsync(() async {
            InAppWebViewPlatform.instance = MockWebViewPlatform();
            when(mockUploadController.uploadInlineViewState).thenReturn(Rx(Right(UIState.idle)));
            when(mockUploadController.listUploadAttachments).thenReturn(RxList<UploadFileState>());
            when(mockRichTextMobileTabletController.richTextController).thenReturn(RichTextController());
            Get.put(composerController!);
            composerController!.richTextMobileTabletController = mockRichTextMobileTabletController;
            composerController!.composerArguments.value = ComposerArguments();
            await showBob();
            composerController!.setupDelegateSendRight();
            if (sendAs != null) await answerDelegations([bobDelegation(sendAs: sendAs)]);
          });
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(child: const Stack(children: [mobile_composer.ComposerView()]), providerContainer: container),
            logicalSize: size,
          );
          await tester.pump();
        }

        Future<void> unmount(WidgetTester tester) async {
          await tester.pumpWidget(const SizedBox.shrink());
          // Outlasts the 500 ms contact permission check the composer schedules once ready.
          await tester.pump(const Duration(milliseconds: 500));
        }

        testWidgets('SHOULD take at once the owner\'s rule another composer already read, and read it again', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          final bobMailbox = ActiveAccount.delegated(
            DelegationFixtures.withSendAs(DelegationFixtures.session()),
            DelegationFixtures.bobAccountId,
          );
          final otherComposer = container.listen(delegatedSendAsProvider(bobMailbox), (_, __) {});
          addTearDown(otherComposer.close);
          await tester.runAsync(() async {
            await pumpEventQueue();
            delegatedAccounts.pendingLoads.single.complete([bobDelegation(sendAs: false)]);
            await pumpEventQueue();
          });

          await pumpComposerView(tester);

          expect(composerController!.sendRightMailbox, bobMailbox);
          expect(composerController!.delegatedSendMode?.right, DelegateSendRight.onBehalfOnly);
          expect(delegatedAccounts.pendingLoads, hasLength(2));
          await unmount(tester);
        });

        testWidgets('SHOULD read the owner\'s rule once shown and stop once closed', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await pumpComposerView(tester);
          final bobMailbox = composerController!.sendRightMailbox!;
          expect(container.exists(delegatedSendModeProvider(bobMailbox)), isTrue);

          await tester.runAsync(() async {
            delegatedAccounts.pendingLoads.single.complete([bobDelegation(sendAs: false)]);
            await pumpEventQueue();
          });
          await tester.pump();
          expect(composerController!.delegatedSendMode?.right, DelegateSendRight.onBehalfOnly);

          // Closes the composer but keeps the app's provider scope, as on a real close.
          await tester.pumpWidget(WidgetFixtures.makeTestableWidget(child: const SizedBox.shrink(), providerContainer: container));
          // Outlasts the 500 ms contact permission check the composer schedules once ready.
          await tester.pump(const Duration(milliseconds: 500));
          expect(container.exists(delegatedSendModeProvider(bobMailbox)), isFalse);
          await unmount(tester);
        });

        testWidgets('SHOULD show me as Sent by without a hide button WHEN the owner allows only on-behalf', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await pumpComposerView(tester, sendAs: false);

          final sentBy = tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget));
          expect(sentBy.sender, aliceWriter);
          expect(sentBy.onSendAnonymously, isNull);
          expect(sentBy.isLocked, isTrue);
          expect(find.byKey(const Key(UiKeys.sendOnBehalfButton)), findsNothing);

          await unmount(tester);
        });

        testWidgets('SHOULD send on behalf from the bottom bar and show Sent by WHEN the owner lets me choose', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await pumpComposerView(tester, sendAs: true);
          expect(find.byType(SentByComposerWidget), findsNothing);

          await tester.tap(find.byKey(const Key(UiKeys.sendOnBehalfButton)));
          await tester.pump();

          expect(composerController!.isSendingOnBehalf, isTrue);
          expect(tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget)).sender, aliceWriter);
          expect(tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget)).isLocked, isFalse);

          await unmount(tester);
        });

        testWidgets('SHOULD show Sent by at once WHEN another composer turns on sending on behalf', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await pumpComposerView(tester, sendAs: true);
          expect(find.byType(SentByComposerWidget), findsNothing);

          await tester.runAsync(() => container.read(sendOnBehalfChoiceOf(bobMailbox()).notifier).toggle());
          await tester.pump();

          expect(tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget)).sender, aliceWriter);
          expect(composerController!.isSendingOnBehalf, isTrue);

          await unmount(tester);
        });

        testWidgets('SHOULD show me as Sent by without a hide button WHEN the owner allows only on-behalf, on a phone', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await pumpComposerView(tester, sendAs: false, size: const Size(400, 800));

          final sentBy = tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget));
          expect(sentBy.sender, aliceWriter);
          expect(sentBy.onSendAnonymously, isNull);
          expect(sentBy.isLocked, isTrue);

          await unmount(tester);
        });

        testWidgets('SHOULD offer to hide me WHEN I send as the owner with a team identity', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          final teamRoot = PresentationMailbox(
            MailboxId(Id('team-root')),
            namespace: Namespace('TeamMailbox[${DelegationFixtures.bobAddress}]'),
          );
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
          await pumpComposerView(tester, sendAs: true);

          final sentBy = tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget));
          expect(composerController!.isSendingOnBehalf, isFalse);
          expect(sentBy.isLocked, isTrue);
          sentBy.onSendAnonymously!();
          expect(composerController!.isSendingAnonymously.value, isTrue);

          await unmount(tester);
        });

        testWidgets('SHOULD NOT offer to hide me WHEN I send on behalf with a team identity', (tester) async {
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          final teamRoot = PresentationMailbox(
            MailboxId(Id('team-root')),
            namespace: Namespace('TeamMailbox[${DelegationFixtures.bobAddress}]'),
          );
          mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
          addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
          await pumpComposerView(tester, sendAs: false);

          final sentBy = tester.widget<SentByComposerWidget>(find.byType(SentByComposerWidget));
          expect(sentBy.sender, aliceWriter);
          expect(sentBy.onSendAnonymously, isNull);
          expect(sentBy.isLocked, isTrue);

          await unmount(tester);
        });
      });

      test('SHOULD offer sending on behalf in More only WHEN the owner lets me choose', () async {
        await showBob();
        composerController!.setupDelegateSendRight();
        await answerDelegations([bobDelegation(sendAs: false)]);

        expect(composerController!.contextMenuActionTypes, isNot(contains(ComposerActionType.sendOnBehalf)));

        composerController!.applyDelegatedSendMode(DelegatedSendMode(
          right: DelegateSendRight.choosable,
          isOnBehalfChosen: false,
          writer: aliceWriter,
        ));

        expect(composerController!.contextMenuActionTypes, contains(ComposerActionType.sendOnBehalf));
      });

      test('SHOULD NOT offer sending anonymously WHEN I send, or may fall back to sending, on behalf with a team identity', () async {
        final teamRoot = PresentationMailbox(
          MailboxId(Id('team-root')),
          namespace: Namespace('TeamMailbox[${DelegationFixtures.bobAddress}]'),
        );
        mockMailboxDashBoardController.mailboxesOverride = {teamRoot.id: teamRoot};
        addTearDown(() => mockMailboxDashBoardController.mailboxesOverride = {});
        await showBob();
        composerController!.setupDelegateSendRight();
        await answerDelegations([bobDelegation(sendAs: true)]);
        composerController!.identitySelected.value = Identity(email: DelegationFixtures.bobAddress);

        DelegatedSendMode choosable({required bool isOnBehalfChosen}) =>
            DelegatedSendMode(right: DelegateSendRight.choosable, isOnBehalfChosen: isOnBehalfChosen, writer: aliceWriter);

        composerController!.applyDelegatedSendMode(choosable(isOnBehalfChosen: false));
        expect(composerController!.contextMenuActionTypes, contains(ComposerActionType.sendAnonymously));

        composerController!.applyDelegatedSendMode(
          DelegatedSendMode(right: DelegateSendRight.pending, isOnBehalfChosen: false, writer: aliceWriter),
        );
        expect(composerController!.contextMenuActionTypes, isNot(contains(ComposerActionType.sendAnonymously)));

        composerController!.applyDelegatedSendMode(choosable(isOnBehalfChosen: true));
        expect(composerController!.contextMenuActionTypes, isNot(contains(ComposerActionType.sendAnonymously)));

        composerController!.applyDelegatedSendMode(
          DelegatedSendMode(right: DelegateSendRight.onBehalfOnly, isOnBehalfChosen: false, writer: aliceWriter),
        );
        expect(composerController!.contextMenuActionTypes, isNot(contains(ComposerActionType.sendAnonymously)));
      });
    });

    group('setupListIdentities of the shown account:', () {
      final serverDefault = Identity(
        id: IdentityId(Id('server-default')),
        name: 'Server default',
        email: DelegationFixtures.bobAddress,
        mayDelete: false,
      );
      final editable = Identity(
        id: IdentityId(Id('editable')),
        name: 'Editable',
        email: DelegationFixtures.bobAddress,
        mayDelete: true,
      );

      final bobShown = ActiveAccount.delegated(
        DelegationFixtures.session(),
        DelegationFixtures.bobAccountId,
      );

      void arrangeShownAccount(ActiveAccount shown, List<Identity> identities) {
        addTearDown(() {
          mockMailboxDashBoardController.currentAccountId = AccountFixtures.aliceAccountId;
          mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
          mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
              ShownAccountCapabilities.of(null);
        });
        mockMailboxDashBoardController.currentAccountId = shown.accountId;
        mockMailboxDashBoardController.currentSession = shown.session;
        mockMailboxDashBoardController.shownAccountCapabilitiesOverride =
            ShownAccountCapabilities.of(shown);
        when(mockGetAllIdentitiesInteractor.execute(any, shown.accountId)).thenAnswer(
          (_) => Stream.value(Right(GetAllIdentitiesSuccess(identities, null))),
        );
      }

      test(
        'SHOULD offer the server default identities '
        'WHEN a delegated account that has no editable identity is shown',
        () async {
          arrangeShownAccount(bobShown, [serverDefault]);

          await composerController!.setupListIdentities();

          expect(composerController!.listFromIdentities, [serverDefault]);
        },
      );

      test(
        'SHOULD offer only the editable identities '
        'WHEN a delegated account that has some is shown',
        () async {
          arrangeShownAccount(bobShown, [serverDefault, editable]);

          await composerController!.setupListIdentities();

          expect(composerController!.listFromIdentities, [editable]);
        },
      );

      test(
        'SHOULD NOT offer the server default identities '
        'WHEN my own account is shown',
        () async {
          arrangeShownAccount(ActiveAccount.personal(DelegationFixtures.session()), [serverDefault]);

          await composerController!.setupListIdentities();

          expect(composerController!.listFromIdentities, isEmpty);
          verify(mockGetAllIdentitiesInteractor.execute(any, DelegationFixtures.aliceAccountId))
              .called(1);
        },
      );
    });

    group('onKeyboardShortcutDispose:', () {
      testWidgets(
        'SHOULD NOT cut the composer focus subtree before the composer view unmounts '
        'WHEN a recipient scope is still marked for focus',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          composerController!.onKeyboardShortcutInit();
          final recipientFocusNode = FocusNode();
          addTearDown(recipientFocusNode.dispose);
          final isComposerMounted = ValueNotifier(true);
          addTearDown(isComposerMounted.dispose);

          await tester.pumpWidget(ValueListenableBuilder<bool>(
            valueListenable: isComposerMounted,
            builder: (_, mounted, __) {
              if (!mounted) {
                // Like a provider listener unfocusing during the build of the frame that unmounts the composer.
                recipientFocusNode.unfocus();
                return const SizedBox();
              }
              return Focus(
                focusNode: composerController!.keyboardShortcutFocusNode,
                child: FocusScope(
                  child: Focus(
                    focusNode: recipientFocusNode,
                    child: const SizedBox(),
                  ),
                ),
              );
            },
          ));
          recipientFocusNode.requestFocus();
          await tester.pump();

          final keyboardShortcutFocusNode = composerController!.keyboardShortcutFocusNode!;
          composerController!.onKeyboardShortcutDispose();
          isComposerMounted.value = false;
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(recipientFocusNode.hasFocus, isFalse);
          expect(
            () => ChangeNotifier.debugAssertNotDisposed(keyboardShortcutFocusNode),
            throwsFlutterError,
          );
        },
      );
    });
  });

  group('restricted distribution:', () {
    final restrictedKeywords = {RestrictedDistribution.keywordIdentifier: true};

    ComposerRestrictedDistributionSource source() => Get.find<ComposerRestrictedDistributionSource>();

    bool flagOf(ComposerController controller) => source().isRestrictedOf(controller.composerId);

    ComposerController setupWith(EmailActionType actionType, ComposerArguments arguments) {
      final controller = composerController!..currentEmailActionType = actionType;
      controller.setupRestrictedDistribution(arguments);
      return controller;
    }

    for (final actionType in [
      EmailActionType.editDraft,
      EmailActionType.editAsNewEmail,
      EmailActionType.reopenComposerBrowser,
      EmailActionType.restoreComposerFromPersistentCache,
    ]) {
      test('should reopen a restricted email restricted for $actionType', () {
        final controller = setupWith(
          actionType,
          ComposerArguments(
            emailActionType: actionType,
            presentationEmail: PresentationEmail(keywords: restrictedKeywords),
          ),
        );

        expect(flagOf(controller), isTrue);
      });

      test('should reopen an email without the dr keyword unrestricted for $actionType', () {
        final controller = setupWith(
          actionType,
          ComposerArguments(emailActionType: actionType, presentationEmail: PresentationEmail()),
        );

        expect(flagOf(controller), isFalse);
      });
    }

    test('should reopen a restricted email of the sending queue restricted', () {
      final controller = setupWith(
        EmailActionType.editSendingEmail,
        ComposerArguments(
          emailActionType: EmailActionType.editSendingEmail,
          sendingEmail: SendingEmail(
            sendingId: 'sending-1',
            email: Email(keywords: restrictedKeywords),
            emailActionType: EmailActionType.compose,
            createTime: DateTime(2026),
          ),
        ),
      );

      expect(flagOf(controller), isTrue);
    });

    for (final actionType in [
      EmailActionType.compose,
      EmailActionType.composeFromContentShared,
    ]) {
      test('should start unrestricted for $actionType whatever the source email holds', () {
        source().setRestricted(null, true);

        final controller = setupWith(
          actionType,
          ComposerArguments(
            emailActionType: actionType,
            presentationEmail: PresentationEmail(keywords: restrictedKeywords),
          ),
        );

        expect(flagOf(controller), isFalse);
      });
    }

    group('answering:', () {
      final answeredId = EmailId(Id('answered-1'));
      final answeredByHeader = EmailAnswering(EmailAnswering.answeredKeyword, answeredId);
      final draftId = EmailId(Id('draft-1'));
      late _FakeGetEmailByIdInteractor interactor;

      bool isRequired(ComposerController controller) =>
          source().isRequiredOf(controller.composerId);

      setUp(() {
        interactor = _FakeGetEmailByIdInteractor();
        Get.put<GetEmailByIdInteractor>(interactor);
      });

      tearDown(() {
        Get.delete<GetEmailByIdInteractor>(force: true);
        mockMailboxDashBoardController.currentSession = SessionFixtures.aliceSession;
      });

      Future<ComposerController> lockedDraft({EmailAnswering? answering}) async {
        final arguments = ComposerArguments(
          emailActionType: EmailActionType.editDraft,
          presentationEmail: PresentationEmail(id: draftId, keywords: restrictedKeywords),
        );
        final controller = setupWith(EmailActionType.editDraft, arguments)..composerArguments.value = arguments;
        controller.answering = answering;
        return controller;
      }

      for (final actionType in [EmailActionType.reply, EmailActionType.replyAll, EmailActionType.replyToList]) {
        test('should lock $actionType of a restricted email and remember what it answers', () {
          final controller = setupWith(
            actionType,
            ComposerArguments(
              emailActionType: actionType,
              presentationEmail: PresentationEmail(id: answeredId, keywords: restrictedKeywords),
            ),
          );

          expect(isRequired(controller), isTrue);
          expect(flagOf(controller), isTrue);
          expect(controller.answering, answeredByHeader);
        });
      }

      test('should not lock a reply of an email without the dr keyword', () {
        final controller = setupWith(
          EmailActionType.reply,
          ComposerArguments(
            emailActionType: EmailActionType.reply,
            presentationEmail: PresentationEmail(id: answeredId),
          ),
        );

        expect(isRequired(controller), isFalse);
        expect(flagOf(controller), isFalse);
        expect(controller.answering, answeredByHeader);
      });

      test('should not lock a reply WHEN the account turned the feature off', () {
        putComposerRestrictedDistributionSource(ProviderContainer(overrides: [
          restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.off),
        ]));

        final controller = setupWith(
          EmailActionType.reply,
          ComposerArguments(
            emailActionType: EmailActionType.reply,
            presentationEmail: PresentationEmail(id: answeredId, keywords: restrictedKeywords),
          ),
        );

        expect(isRequired(controller), isFalse);
      });

      for (final actionType in [EmailActionType.reply, EmailActionType.forward]) {
        test('should lock $actionType WHEN the account turns the feature on after it opened', () {
          final container = containerWithChangingStatus();
          changeRestrictedDistributionStatus(container, RestrictedDistributionStatus.off);
          putComposerRestrictedDistributionSource(container);
          final controller = setupWith(
            actionType,
            ComposerArguments(
              emailActionType: actionType,
              presentationEmail: PresentationEmail(id: answeredId, keywords: restrictedKeywords),
            ),
          );
          expect(isRequired(controller), isFalse);
          expect(flagOf(controller), isFalse);

          changeRestrictedDistributionStatus(container, RestrictedDistributionStatus.on);

          expect(isRequired(controller), isTrue);
          expect(flagOf(controller), isTrue);
        });
      }

      for (final (name, keywords, isLocked) in [
        ('lock a forward of a restricted email', restrictedKeywords, true),
        ('not lock a forward of an email without the dr keyword', null, false),
      ]) {
        test('should $name and remember what it forwards', () {
          final controller = setupWith(
            EmailActionType.forward,
            ComposerArguments(
              emailActionType: EmailActionType.forward,
              presentationEmail: PresentationEmail(id: answeredId, keywords: keywords),
            ),
          );

          expect(isRequired(controller), isLocked);
          expect(controller.answering?.keyword, EmailAnswering.forwardedKeyword);
        });
      }

      ComposerController queued(
        EmailActionType actionType, {
        EmailId? answeredEmailId,
        EmailAnswering? answering,
        MessageIdsHeaderValue? inReplyTo,
      }) => setupWith(
        EmailActionType.editSendingEmail,
        ComposerArguments.fromSendingEmail(SendingEmail(
          sendingId: 'sending-1',
          email: Email(keywords: restrictedKeywords, inReplyTo: inReplyTo),
          emailActionType: actionType,
          createTime: DateTime(2026),
          emailIdAnsweredOrForwarded: answeredEmailId,
          answering: answering,
        )),
      );

      test('should keep a queued reply locked WHEN the answered email is restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords))));
        final controller = queued(EmailActionType.reply, answeredEmailId: answeredId);
        await pumpEventQueue();

        expect(isRequired(controller), isTrue);
        expect(controller.answering, answeredByHeader);
        expect(interactor.requestedIds, [answeredId]);
      });

      test('should release a queued reply WHEN the answered email is not restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));
        final controller = queued(EmailActionType.reply, answeredEmailId: answeredId);
        await pumpEventQueue();

        expect(isRequired(controller), isFalse);
        expect(flagOf(controller), isTrue);
      });

      for (final forwarded in [
        (name: 'keep a queued forward locked WHEN the forwarded email is restricted', email: PresentationEmail(keywords: restrictedKeywords), isRequired: true),
        (name: 'release a queued forward WHEN the forwarded email is not restricted', email: PresentationEmail(), isRequired: false),
      ]) {
        test('should ${forwarded.name}', () async {
          interactor.emit(Right(GetEmailByIdSuccess(forwarded.email)));
          final controller = queued(EmailActionType.forward, answeredEmailId: answeredId);
          await pumpEventQueue();

          expect(isRequired(controller), forwarded.isRequired);
          expect(flagOf(controller), isTrue);
          expect(interactor.requestedIds, [answeredId]);
        });
      }

      for (final actionType in [
        EmailActionType.editDraft,
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
      ]) {
        test('should release a queued $actionType WHEN it answers nothing', () async {
          final controller = queued(actionType, answeredEmailId: EmailId(Id('draft-1')));
          await pumpEventQueue();

          expect(isRequired(controller), isFalse);
          expect(interactor.requestedIds, isEmpty);
        });

        test('should keep a queued $actionType locked WHEN it only has an In-Reply-To', () async {
          final controller = queued(actionType, inReplyTo: MessageIdsHeaderValue({'original@example.com'}));
          await pumpEventQueue();

          expect(isRequired(controller), isTrue);
        });
      }

      for (final answeredEmail in [
        (name: 'restricted', email: PresentationEmail(keywords: restrictedKeywords), isRequired: true),
        (name: 'not restricted', email: PresentationEmail(), isRequired: false),
      ]) {
        test('should check a queued draft against the ${answeredEmail.name} email it answers', () async {
          interactor.emit(Right(GetEmailByIdSuccess(answeredEmail.email)));
          final controller = queued(EmailActionType.editDraft, answering: answeredByHeader);
          await pumpEventQueue();

          expect(controller.answering, answeredByHeader);
          expect(isRequired(controller), answeredEmail.isRequired);
          expect(interactor.requestedIds, [answeredId]);
        });
      }

      test('should release a queued draft WHEN it forwards an email that is not restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));
        final forwarding = EmailAnswering(EmailAnswering.forwardedKeyword, answeredId);
        final controller = queued(EmailActionType.editDraft, answering: forwarding);
        await pumpEventQueue();

        expect(isRequired(controller), isFalse);
        expect(interactor.requestedIds, [answeredId]);
      });

      test('should keep a queued draft locked WHEN what it answers is unknown', () async {
        final controller = queued(EmailActionType.editDraft, answering: EmailAnswering.unknown);
        await pumpEventQueue();

        expect(isRequired(controller), isTrue);
      });

      test('should release a queued email WHEN it answers nothing', () async {
        final controller = queued(EmailActionType.compose);
        await pumpEventQueue();

        expect(isRequired(controller), isFalse);
      });

      test('should restore what a reopened composer answers from its arguments', () {
        final controller = setupWith(
          EmailActionType.reopenComposerBrowser,
          ComposerArguments(
            emailActionType: EmailActionType.reopenComposerBrowser,
            presentationEmail: PresentationEmail(keywords: restrictedKeywords),
            answering: answeredByHeader,
          ),
        );

        expect(controller.answering, answeredByHeader);
        expect(isRequired(controller), isTrue);
      });

      test('should keep a restored composer locked WHEN the answered email is restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords))));
        final controller = setupWith(
          EmailActionType.restoreComposerFromPersistentCache,
          ComposerArguments(
            emailActionType: EmailActionType.restoreComposerFromPersistentCache,
            presentationEmail: PresentationEmail(keywords: restrictedKeywords),
            answering: answeredByHeader,
          ),
        );
        await pumpEventQueue();

        expect(isRequired(controller), isTrue);
        expect(interactor.requestedIds, [answeredId]);
      });

      test('should release a draft WHEN the answered email is not restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: true);

        expect(isRequired(controller), isFalse);
        expect(flagOf(controller), isTrue);
        expect(interactor.requestedIds, [answeredId]);
      });

      for (final forwarded in [
        (name: 'keep a forward draft locked WHEN the forwarded email is restricted', state: Right<Failure, Success>(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords))), isRequired: true),
        (name: 'keep a forward draft locked WHEN the forwarded email is gone', state: Left<Failure, Success>(GetEmailByIdFailure(Exception('not found'))), isRequired: true),
        (name: 'release a forward draft WHEN the forwarded email is not restricted', state: Right<Failure, Success>(GetEmailByIdSuccess(PresentationEmail())), isRequired: false),
      ]) {
        test('should ${forwarded.name}', () async {
          interactor.emit(forwarded.state);
          final controller = await lockedDraft(
            answering: EmailAnswering(EmailAnswering.forwardedKeyword, answeredId),
          );

          await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: true);

          expect(isRequired(controller), forwarded.isRequired);
          expect(interactor.requestedIds, [answeredId]);
        });
      }

      test('should keep a draft locked WHEN the answered email is restricted', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords))));
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(isRequired(controller), isTrue);
      });

      test('should keep a draft locked WHEN the answered email is gone', () async {
        interactor.emit(Left(GetEmailByIdFailure(Exception('not found'))));
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(isRequired(controller), isTrue);
      });

      test('should keep a draft locked WHEN reading the answered email throws', () async {
        interactor.error = Exception('network');
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(isRequired(controller), isTrue);
      });

      test('should keep a draft locked WHEN there is no session', () async {
        mockMailboxDashBoardController.currentSession = null;
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(isRequired(controller), isTrue);
        expect(interactor.requestedIds, isEmpty);
      });

      test('should lock a draft without header WHEN it has an In-Reply-To', () async {
        final controller = await lockedDraft();

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: true);

        expect(isRequired(controller), isTrue);
        expect(interactor.requestedIds, isEmpty);
      });

      test('should release a draft without header WHEN it has no In-Reply-To', () async {
        final controller = await lockedDraft();

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(isRequired(controller), isFalse);
      });

      test('should not read the server WHEN the draft is not locked', () async {
        final controller = composerController!;
        controller.answering = answeredByHeader;

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: true);

        expect(interactor.requestedIds, isEmpty);
        expect(isRequired(controller), isFalse);
      });

      test('should leave a closed composer alone WHEN the answer arrives late', () async {
        interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));
        final controller = await lockedDraft(answering: answeredByHeader);
        controller.onDelete.call();

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(controller.isClosed, isTrue);
        expect(isRequired(controller), isFalse);
      });

      test('should keep the next composer locked WHEN the answered email of a closed draft arrives late', () async {
        interactor
          ..gate = Completer<void>()
          ..emit(Right(GetEmailByIdSuccess(PresentationEmail())));
        final closed = await lockedDraft(answering: answeredByHeader);
        final releasing = closed.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);
        await pumpEventQueue();
        expect(interactor.requestedIds, [answeredId]);

        closed.onDelete.call();
        // Every phone composer shares the null id.
        source().setRequired(null, true);
        interactor.gate!.complete();
        await releasing;

        expect(source().isRequiredOf(null), isTrue);
      });

      test('should ask for the keywords of the answered email', () async {
        final controller = await lockedDraft(answering: answeredByHeader);

        await controller.releaseRestrictedDistributionOfDraft(hasInReplyTo: false);

        expect(interactor.propertiesById[answeredId]?.value, {EmailProperty.keywords});
      });

      for (final reopened in [
        (name: 'keep a reopened composer locked WHEN it only has an In-Reply-To', messageId: MessageIdsHeaderValue({'original@example.com'}), isRequired: true),
        (name: 'release a reopened composer WHEN it answers nothing', messageId: null, isRequired: false),
      ]) {
        test('should ${reopened.name}', () async {
          final controller = setupWith(
            EmailActionType.reopenComposerBrowser,
            ComposerArguments(
              emailActionType: EmailActionType.reopenComposerBrowser,
              presentationEmail: PresentationEmail(keywords: restrictedKeywords),
              messageId: reopened.messageId,
            ),
          );
          await pumpEventQueue();

          expect(isRequired(controller), reopened.isRequired);
          expect(flagOf(controller), isTrue);
        });
      }

      test('should not take what the original answers WHEN it is edited as new', () {
        final controller = composerController!..currentEmailActionType = EmailActionType.editAsNewEmail;

        controller.setupAnsweringOfDraft(
          Email(headers: {EmailHeader(EmailAnswering.headerName, answeredByHeader.headerValue)}),
        );

        expect(controller.answering, isNull);
      });

      group('answering of a draft:', () {
        final headersAnswering = Right<Failure, Success>(GetEmailByIdSuccess(PresentationEmail(
            emailHeader: [EmailHeader(EmailAnswering.headerName, answeredByHeader.headerValue)])));

        test('should not read a draft that already knows what it answers', () async {
          final controller = await lockedDraft(answering: answeredByHeader);

          await controller.resolveAnsweringOfDraft();

          expect(interactor.requestedIds, isEmpty);
        });

        test('should not read a draft that is not locked', () async {
          final controller = await lockedDraft();
          source().setRequired(controller.composerId, false);

          await controller.resolveAnsweringOfDraft();

          expect(interactor.requestedIds, isEmpty);
        });

        test('should not read a composer that is not a draft', () async {
          final controller = await lockedDraft();
          controller.currentEmailActionType = EmailActionType.editAsNewEmail;

          await controller.resolveAnsweringOfDraft();

          expect(interactor.requestedIds, isEmpty);
        });

        test('should not read a draft without an id', () async {
          final controller = await lockedDraft();
          controller.composerArguments.value = ComposerArguments(emailActionType: EmailActionType.editDraft);

          await controller.resolveAnsweringOfDraft();

          expect(interactor.requestedIds, isEmpty);
          expect(isRequired(controller), isTrue);
        });

        test('should keep what a draft answers WHEN it was found while its headers were read', () async {
          interactor.resultsById[draftId] = headersAnswering;
          final controller = await lockedDraft();
          final forwarding = EmailAnswering(EmailAnswering.forwardedKeyword, answeredId);

          final resolving = controller.resolveAnsweringOfDraft();
          controller.answering = forwarding;
          await resolving;

          expect(controller.answering, forwarding);
        });

        test('should read the last saved copy WHEN the opened draft was replaced by a save', () async {
          final savedId = EmailId(Id('saved-copy'));
          interactor.resultsById[savedId] = headersAnswering;
          final controller = await lockedDraft();
          controller.emailIdEditing = savedId;

          await controller.resolveAnsweringOfDraft();

          expect(interactor.requestedIds.first, savedId);
          expect(controller.answering, answeredByHeader);
        });

        test('should not name an unknown email WHEN an ordinary draft only has an In-Reply-To', () async {
          final controller = await lockedDraft();
          source().setRequired(controller.composerId, false);

          controller.setupAnsweringOfDraft(Email(headers: {EmailHeader('In-Reply-To', '<answered@example.com>')}));

          expect(controller.answering, isNull);
        });

        test('should settle a locked draft as unknown without reading that email WHEN it only has an In-Reply-To', () async {
          final controller = await lockedDraft();

          controller.setupAnsweringOfDraft(Email(headers: {EmailHeader('In-Reply-To', '<answered@example.com>')}));
          await pumpEventQueue();

          expect(controller.answering, EmailAnswering.unknown);
          expect(isRequired(controller), isTrue);
          expect(interactor.requestedIds, isEmpty);
        });

        test('should leave a closed composer alone WHEN the draft headers arrive late', () async {
          interactor.resultsById[draftId] = headersAnswering;
          final controller = await lockedDraft();
          controller.onDelete.call();

          await controller.resolveAnsweringOfDraft();

          expect(controller.answering, isNull);
        });
      });

      group('while required:', () {
        final bccOfIdentity = EmailAddress(null, 'audit@example.com');
        final identityWithBcc = Identity(id: IdentityId(Id('with-bcc')), name: 'Audit', bcc: {bccOfIdentity});
        final kept = EmailAddress(null, 'kept@example.com');
        final removed = EmailAddress(null, 'removed@example.com');
        final added = EmailAddress(null, 'added@example.com');

        setUp(() {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          composerController!.richTextWebController = mockRichTextWebController;
        });

        test('should add the Bcc of an identity WHEN the restriction is not required', () async {
          await composerController!.selectIdentity(identityWithBcc);

          expect(composerController!.listBccEmailAddress, [bccOfIdentity]);
        });

        for (final restriction in [
          (name: 'keep the Bcc of the former identity WHEN the restriction is required', isRequired: true, bcc: [bccOfIdentity]),
          (name: 'remove the Bcc of the former identity WHEN the restriction is not required', isRequired: false, bcc: <EmailAddress>[]),
        ]) {
          test('should ${restriction.name}', () async {
            final controller = composerController!;
            await controller.selectIdentity(identityWithBcc);
            source().setRequired(controller.composerId, restriction.isRequired);

            await controller.selectIdentity(Identity(id: IdentityId(Id('plain')), name: 'Plain'));

            expect(controller.listBccEmailAddress, restriction.bcc);
          });
        }

        for (final restriction in [
          (name: 'commit no typed recipient and clear it WHEN the restriction is required', isRequired: true, to: <EmailAddress>[]),
          (name: 'commit a typed recipient WHEN the restriction is not required', isRequired: false, to: [added]),
        ]) {
          test('should ${restriction.name}', () {
            final controller = composerController!;
            source().setRequired(controller.composerId, restriction.isRequired);
            controller.toEmailAddressController.text = added.email!;

            controller.autoCreateEmailTag();

            expect(controller.listToEmailAddress, restriction.to);
            expect(controller.toEmailAddressController.text.isEmpty, restriction.isRequired);
          });
        }

        test('should not add the Bcc of an identity WHEN the restriction is required', () async {
          final controller = composerController!;
          source().setRequired(controller.composerId, true);

          await controller.selectIdentity(identityWithBcc);

          expect(controller.listBccEmailAddress, isEmpty);
        });

        for (final prefix in [PrefixEmailAddress.to, PrefixEmailAddress.cc, PrefixEmailAddress.bcc, PrefixEmailAddress.replyTo]) {
          List<EmailAddress> listOf(ComposerController controller) => switch (prefix) {
                PrefixEmailAddress.to => controller.listToEmailAddress,
                PrefixEmailAddress.cc => controller.listCcEmailAddress,
                PrefixEmailAddress.bcc => controller.listBccEmailAddress,
                _ => controller.listReplyToEmailAddress,
              };

          test('should only remove recipients of $prefix WHEN the restriction is required', () {
            final controller = composerController!;
            controller.updateListEmailAddress(prefix, [kept, removed]);
            source().setRequired(controller.composerId, true);

            controller.updateListEmailAddress(prefix, [kept, removed, added]);
            expect(listOf(controller), [kept, removed]);

            controller.updateListEmailAddress(prefix, [kept]);
            expect(listOf(controller), [kept]);
          });
        }

        test('should accept any recipient WHEN the restriction is not required', () {
          final controller = composerController!;

          controller.updateListEmailAddress(PrefixEmailAddress.to, [kept, added]);

          expect(controller.listToEmailAddress, [kept, added]);
        });

        test('should add no recipient to a prefix without a list WHEN the restriction is required', () {
          final controller = composerController!;
          source().setRequired(controller.composerId, true);

          controller.updateListEmailAddress(PrefixEmailAddress.from, [added]);

          expect(controller.listToEmailAddress, isEmpty);
        });
      });

      group('draft content:', () {
        final draftWithAnswering = Email(
          individualHeaders: {EmailAnswering.header: TextHeaderValue(answeredByHeader.headerValue)},
        );

        Future<ComposerController> openDraft(Email draft) async {
          when(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: anyNamed('additionalProperties'),
          )).thenAnswer((_) => Stream.value(
              Right(GetEmailContentSuccess(htmlEmailContent: '<p>x</p>', emailCurrent: draft))));
          final controller = composerController!..currentEmailActionType = EmailActionType.editDraft;
          final arguments = ComposerArguments(
            emailActionType: EmailActionType.editDraft,
            displayMode: ScreenDisplayMode.normal,
            presentationEmail: PresentationEmail(id: EmailId(Id('draft-1')), keywords: restrictedKeywords),
          );
          controller
            ..composerArguments.value = arguments
            ..setupRestrictedDistribution(arguments);
          await controller.setupEmailContent(arguments);
          await pumpEventQueue();
          return controller;
        }

        test('should ask for the answering header together with the identity header', () async {
          await openDraft(draftWithAnswering);

          final properties = verify(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: captureAnyNamed('additionalProperties'),
          )).captured.single as Properties;
          expect(
            properties.value,
            containsAll([IndividualHeaderIdentifier.identityHeader.value, EmailAnswering.header.value]),
          );
        });

        test('should keep a draft locked WHEN it answers a restricted email', () async {
          interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords))));

          final controller = await openDraft(draftWithAnswering);

          expect(controller.answering, answeredByHeader);
          expect(isRequired(controller), isTrue);
        });

        test('should release a draft WHEN it answers an email that is not restricted', () async {
          interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));

          final controller = await openDraft(draftWithAnswering);

          expect(isRequired(controller), isFalse);
          expect(flagOf(controller), isTrue);
        });

        test('should lock a draft WHEN it has no header but an In-Reply-To', () async {
          final controller = await openDraft(Email(inReplyTo: MessageIdsHeaderValue({'original@example.com'})));

          expect(controller.answering, isNull);
          expect(isRequired(controller), isTrue);
        });

        test('should release a draft WHEN it has neither header nor In-Reply-To', () async {
          final controller = await openDraft(Email(headers: {EmailHeader('Subject', 'Hello')}));

          expect(isRequired(controller), isFalse);
        });

        test('should keep a draft locked WHEN it comes without its headers and the server read fails', () async {
          final controller = await openDraft(Email());

          expect(isRequired(controller), isTrue);
          expect(interactor.skipCacheById[draftId], isTrue);
          expect(interactor.propertiesById[draftId]?.value, {EmailProperty.headers});
        });

        test('should keep a draft locked WHEN the server returns it without headers too', () async {
          interactor.resultsById[draftId] = Right(GetEmailByIdSuccess(PresentationEmail()));

          final controller = await openDraft(Email());

          expect(controller.answering, isNull);
          expect(isRequired(controller), isTrue);
        });

        test('should release a draft without its headers WHEN the server shows it answers nothing', () async {
          interactor.resultsById[draftId] = Right(GetEmailByIdSuccess(
              PresentationEmail(emailHeader: [EmailHeader('Subject', 'Hello')])));

          final controller = await openDraft(Email());

          expect(isRequired(controller), isFalse);
        });

        test('should read what a draft without its headers answers from the server', () async {
          interactor.resultsById[draftId] = Right(GetEmailByIdSuccess(PresentationEmail(
              emailHeader: [EmailHeader(EmailAnswering.headerName, answeredByHeader.headerValue)])));
          interactor.resultsById[answeredId] = Right(GetEmailByIdSuccess(PresentationEmail(keywords: restrictedKeywords)));

          final controller = await openDraft(Email());

          expect(controller.answering, answeredByHeader);
          expect(isRequired(controller), isTrue);
        });

        test('should read what a draft answers WHEN its content comes from the cache', () async {
          interactor.emit(Right(GetEmailByIdSuccess(PresentationEmail())));
          final controller = composerController!..currentEmailActionType = EmailActionType.editDraft;
          when(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: anyNamed('additionalProperties'),
          )).thenAnswer((_) => Stream.value(Right(GetEmailContentFromCacheSuccess(
              htmlEmailContent: '<p>x</p>', emailCurrent: draftWithAnswering))));
          final arguments = ComposerArguments(
            emailActionType: EmailActionType.editDraft,
            displayMode: ScreenDisplayMode.normal,
            presentationEmail: PresentationEmail(id: EmailId(Id('draft-1')), keywords: restrictedKeywords),
          );
          controller.setupRestrictedDistribution(arguments);

          await controller.setupEmailContent(arguments);
          await pumpEventQueue();

          expect(controller.answering, answeredByHeader);
          expect(isRequired(controller), isFalse);
        });

        test('should keep a draft locked WHEN its content fails to load', () async {
          when(mockGetEmailContentInteractor.execute(
            any, any, any, any, any,
            additionalProperties: anyNamed('additionalProperties'),
          )).thenAnswer((_) => Stream.value(Left(GetEmailContentFailure(Exception('offline')))));
          final controller = composerController!..currentEmailActionType = EmailActionType.editDraft;
          final arguments = ComposerArguments(
            emailActionType: EmailActionType.editDraft,
            displayMode: ScreenDisplayMode.normal,
            presentationEmail: PresentationEmail(id: EmailId(Id('draft-1')), keywords: restrictedKeywords),
          );
          controller.setupRestrictedDistribution(arguments);

          await controller.setupEmailContent(arguments);
          await pumpEventQueue();

          expect(isRequired(controller), isTrue);
        });
      });

      test('should keep the option on and hide the template WHILE it is required', () {
        final controller = composerController!;
        source().setRequired(controller.composerId, true);

        expect(controller.composerMoreActionTypes, isNot(contains(ComposerActionType.saveAsTemplate)));
        expect(controller.composerMoreActionTypes, contains(ComposerActionType.restrictedDistribution));
      });

      testWidgets('should do nothing WHILE the restriction is required', (tester) async {
        late BuildContext context;
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
          child: Builder(builder: (ctx) {
            context = ctx;
            return const SizedBox.shrink();
          }),
        ));
        await tester.pump();
        final controller = composerController!;
        source().setRequired(controller.composerId, true);

        controller.toggleRestrictedDistribution(context);

        expect(controller.isRestrictedDistribution, isTrue);
        verifyNever(mockAppToast.showToastWarningMessage(any, any));
        verifyNever(mockAppToast.showToastSuccessMessage(any, any));
      });
    });

    test('should offer the option only to an account with the feature or while on', () {
      final controller = composerController!;
      source().setRestricted(null, false);
      expect(controller.restrictedDistributionOption, isNull);

      source().setRestricted(null, true);
      expect(controller.restrictedDistributionOption, isTrue);
    });

    test('should offer the option unchecked to an account with the feature', () {
      putComposerRestrictedDistributionSource(ProviderContainer(overrides: [
        restrictedDistributionStatusProvider.overrideWithValue(RestrictedDistributionStatus.on),
      ]));

      expect(composerController!.restrictedDistributionOption, isFalse);
    });

    test('should list the option in the phone More menu only while it is offered', () {
      final controller = composerController!;
      expect(controller.composerMoreActionTypes, isNot(contains(ComposerActionType.restrictedDistribution)));
      expect(controller.composerMoreActionTypes.length, ComposerActionType.values.length - 1);

      source().setRestricted(null, true);
      expect(controller.composerMoreActionTypes, ComposerActionType.values);
    });

    testWidgets('should toggle the flag and toast its new state', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
        child: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox.shrink();
        }),
      ));
      await tester.pump();
      final controller = composerController!;

      controller.toggleRestrictedDistribution(context);
      expect(controller.isRestrictedDistribution, isTrue);
      verify(mockAppToast.showToastSuccessMessage(any, 'Restricted distribution is enabled')).called(1);

      controller.toggleRestrictedDistribution(context);
      expect(controller.isRestrictedDistribution, isFalse);
      verify(mockAppToast.showToastSuccessMessage(any, 'Restricted distribution is disabled')).called(1);
    });

    // iOS skips the Android selection handles guard, which needs a live editor.
    testWidgets('should show the option checked in the phone context menu and turn it off on tap', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
        child: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox.shrink();
        }),
      ));
      await tester.pump();
      final controller = composerController!;
      source().setRestricted(controller.composerId, true);
      final itemKey = ComposerActionType.restrictedDistribution.getContextMenuItemKey();

      unawaited(controller.handleOpenContextMenu(context, RelativeRect.fill));
      await tester.pumpAndSettle();
      final item = tester.widget<PopupMenuItemActionWidget>(find.byKey(itemKey));
      expect(
        (item.menuAction as PopupMenuItemComposerTypeAction).selectedActions,
        contains(ComposerActionType.restrictedDistribution),
      );
      await tester.tap(find.byKey(itemKey));
      await tester.pumpAndSettle();

      expect(controller.isRestrictedDistribution, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // iOS skips the Android selection handles guard, which needs a live editor.
    testWidgets('should tell why the option stays on in the phone context menu and keep it on tap WHEN it is required', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
        child: Builder(builder: (ctx) {
          context = ctx;
          return const SizedBox.shrink();
        }),
      ));
      await tester.pump();
      final controller = composerController!;
      source()
        ..setRestricted(controller.composerId, true)
        ..setRequired(controller.composerId, true);
      final itemKey = ComposerActionType.restrictedDistribution.getContextMenuItemKey();

      unawaited(controller.handleOpenContextMenu(context, RelativeRect.fill));
      await tester.pumpAndSettle();
      final item = tester.widget<PopupMenuItemActionWidget>(find.byKey(itemKey));
      expect(
        (item.menuAction as PopupMenuItemComposerTypeAction).restrictedDistributionLockReason,
        'Required by the original message',
      );
      await tester.tap(find.byKey(itemKey), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(controller.isRestrictedDistribution, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    test('should forget the flag WHEN the controller closes', () {
      final controller = composerController!;
      source().setRestricted(controller.composerId, true);

      controller.onClose();

      expect(flagOf(controller), isFalse);
    });

    test('should forget the flag when the composer closes', () {
      final controller = composerController!;
      source().setRestricted(null, true);

      controller.disposeRestrictedDistribution();

      expect(flagOf(controller), isFalse);
    });

    test('should restore the restriction WHEN the composer opens', () async {
      Get.routing.args = ComposerArguments(
        emailActionType: EmailActionType.editAsNewEmail,
        presentationEmail: PresentationEmail(keywords: restrictedKeywords),
      );
      addTearDown(() => Get.routing.args = null);

      unawaited(composerController!.setupComposer());
      await pumpEventQueue();

      expect(flagOf(composerController!), isTrue);
    });

    test('should list the option in the phone More menu WHEN the status loads after the composer opened', () async {
      final status = Completer<RestrictedDistributionStatus>();
      final container = ProviderContainer(overrides: [
        restrictedDistributionLoadProvider.overrideWith((ref) => status.future),
      ]);
      addTearDown(container.dispose);
      putComposerRestrictedDistributionSource(container);
      setupWith(EmailActionType.compose, ComposerArguments());

      status.complete(RestrictedDistributionStatus.on);
      await pumpEventQueue();

      expect(composerController!.composerMoreActionTypes, contains(ComposerActionType.restrictedDistribution));
    });

    group('built email:', () {
      const emailContent = '<p>board figures</p>';

      setUp(() {
        PlatformInfo.isTestingForWeb = true;
        composerController?.richTextWebController = mockRichTextWebController;
        composerController?.setTextEditorWeb(emailContent);
        composerController?.composerArguments.value = ComposerArguments();
        composerController?.currentEmailActionType = EmailActionType.compose;
        when(mockUploadController.attachmentsUploaded).thenReturn([]);
        when(mockComposerRepository.removeCollapsedExpandedSignatureEffect(
          emailContent: anyNamed('emailContent'),
        )).thenAnswer((_) async => emailContent);
        when(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).thenAnswer((_) async => Right(UIState.idle));
      });

      tearDown(() => PlatformInfo.isTestingForWeb = false);

      Future<bool> cachedRestriction() async {
        await composerController?.onBeforeReconnect();
        final request = verify(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).captured.single as CreateEmailRequest;
        return request.isRestrictedDistribution;
      }

      test('should cache a restricted composer as restricted', () async {
        source().setRestricted(composerController!.composerId, true);

        expect(await cachedRestriction(), isTrue);
      });

      test('should cache that a composer is locked and what it answers', () async {
        final answering = EmailAnswering(EmailAnswering.answeredKeyword, EmailId(Id('answered-1')));
        source()
          ..setRestricted(composerController!.composerId, true)
          ..setRequired(composerController!.composerId, true);
        composerController!.answering = answering;

        await composerController!.onBeforeReconnect();

        final request = verify(mockSaveComposerCacheInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
          isPersistent: anyNamed('isPersistent'),
        )).captured.single as CreateEmailRequest;
        expect(request.isRestrictedDistributionRequired, isTrue);
        expect(request.answering, answering);
      });

      test('should cache an unrestricted composer as unrestricted', () async {
        expect(await cachedRestriction(), isFalse);
      });

      test('should mark the composer changed WHEN only the restriction is toggled', () async {
        await composerController!.initEmailDraftHash();
        final unrestrictedHash = composerController!.savedEmailDraftHash;

        source().toggle(composerController!.composerId);
        await composerController!.initEmailDraftHash();

        expect(composerController!.savedEmailDraftHash, isNot(unrestrictedHash));
      });

      group('WHEN the account turns out to lack the dr label after a restricted draft reopened:', () {
        late ProviderContainer statusContainer;

        setUp(() {
          statusContainer = containerWithChangingStatus();
          putComposerRestrictedDistributionSource(statusContainer);
          setupWith(
            EmailActionType.editDraft,
            ComposerArguments(presentationEmail: PresentationEmail(keywords: restrictedKeywords)),
          );
        });

        tearDown(() => statusContainer.dispose());

        Future<bool> baselineMatchesComposer() async {
          final baseline = composerController!.savedEmailDraftHash;
          await composerController!.updateSavedEmailDraftHash();
          return composerController!.savedEmailDraftHash == baseline;
        }

        test('should keep an unedited composer unchanged', () async {
          await composerController!.initEmailDraftHash();

          changeRestrictedDistributionStatus(statusContainer, RestrictedDistributionStatus.off);
          await pumpEventQueue();

          expect(composerController!.isRestrictedDistribution, isFalse);
          expect(await baselineMatchesComposer(), isTrue);
        });

        test('should still ask to save an edited composer', () async {
          await composerController!.initEmailDraftHash();
          composerController!.subjectEmail.value = 'edited subject';

          changeRestrictedDistributionStatus(statusContainer, RestrictedDistributionStatus.off);
          await pumpEventQueue();

          expect(await baselineMatchesComposer(), isFalse);
        });

        test('should leave the baseline alone once the composer closed', () async {
          await composerController!.initEmailDraftHash();
          final baseline = composerController!.savedEmailDraftHash;
          composerController!.disposeRestrictedDistribution();
          source().setRestricted(composerController!.composerId, true);

          changeRestrictedDistributionStatus(statusContainer, RestrictedDistributionStatus.off);
          await pumpEventQueue();

          expect(composerController!.savedEmailDraftHash, baseline);
        });
      });

      Future<bool> templateRestriction(WidgetTester tester) async {
        late BuildContext context;
        await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
          child: Builder(builder: (ctx) {
            context = ctx;
            return const SizedBox.shrink();
          }),
        ));
        await tester.pump();
        when(mockSaveTemplateEmailInteractor.execute(
          createEmailRequest: anyNamed('createEmailRequest'),
          createNewMailboxRequest: anyNamed('createNewMailboxRequest'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) => const Stream.empty());

        unawaited(composerController!.handleClickSaveAsTemplateButton(context));
        await tester.pump();

        final request = verify(mockSaveTemplateEmailInteractor.execute(
          createEmailRequest: captureAnyNamed('createEmailRequest'),
          createNewMailboxRequest: anyNamed('createNewMailboxRequest'),
          cancelToken: anyNamed('cancelToken'),
        )).captured.single as CreateEmailRequest;
        Get.back();
        await tester.pump();
        return request.isRestrictedDistribution;
      }

      testWidgets('should save a restricted composer as a restricted template', (tester) async {
        source().setRestricted(composerController!.composerId, true);

        expect(await templateRestriction(tester), isTrue);
      });

      testWidgets('should save an unrestricted composer as an unrestricted template', (tester) async {
        expect(await templateRestriction(tester), isFalse);
      });
    });
  });
}

class _FakeGetEmailByIdInteractor extends Fake implements GetEmailByIdInteractor {
  final requestedIds = <EmailId>[];
  final skipCacheById = <EmailId, bool>{};
  final propertiesById = <EmailId, Properties?>{};
  final resultsById = <EmailId, Either<Failure, Success>>{};
  Either<Failure, Success> _result = Left(GetEmailByIdFailure(Exception('unset')));
  Object? error;

  /// Holds every read until it completes.
  Completer<void>? gate;

  void emit(Either<Failure, Success> result) => _result = result;

  @override
  Stream<Either<Failure, Success>> execute(
    Session session,
    AccountId accountId,
    EmailId emailId, {
    Properties? properties,
    PresentationMailbox? mailboxContain,
    bool skipCache = false,
  }) async* {
    requestedIds.add(emailId);
    skipCacheById[emailId] = skipCache;
    propertiesById[emailId] = properties;
    await gate?.future;
    final thrown = error;
    if (thrown != null) throw thrown;
    yield resultsById[emailId] ?? _result;
  }
}
