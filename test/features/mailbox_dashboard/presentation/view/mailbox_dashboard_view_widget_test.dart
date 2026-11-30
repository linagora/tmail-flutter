import 'dart:async';

import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/views/button/default_close_button_widget.dart';
import 'package:email_recovery/email_recovery/capability_deleted_messages_vault.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide SearchController, State;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_portal/flutter_portal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/utc_date.dart';
import 'package:jmap_dart_client/jmap/mail/vacation/vacation_response.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/quotas/data_types.dart';
import 'package:jmap_dart_client/jmap/quotas/quota.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/extensions/email_id_extensions.dart';
import 'package:model/extensions/mailbox_extension.dart';
import 'package:model/mailbox/expand_mode.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/saas/saas_account_capability.dart';
import 'package:rxdart/subjects.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/send_email_interactor.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/base/widget/hide_inside_cozy_widget.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_capabilities.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/shown_account_capabilities_provider.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/compact_account_switcher.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/standalone_account_avatar_menu.dart';
import 'package:tmail_ui_user/features/delegation/presentation/widgets/viewing_owner_banner.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/app_dashboard/linagora_app.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/app_linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/profile_setting/profile_setting_action_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/navigation_bar/dashboard_navigation_bar.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/cozy_profile_setting_icon.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/profile_setting/profile_setting_icon.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/vacation/widgets/vacation_notification_message_widget.dart';
import 'package:tmail_ui_user/features/download/presentation/controllers/download_controller.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/delete_email_permanently_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/delete_multiple_emails_permanently_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/get_restored_deleted_message_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/mark_as_email_read_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/mark_as_star_email_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/move_to_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/restore_deleted_message_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/unsubscribe_email_interactor.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/get_session_interactor.dart';
import 'package:tmail_ui_user/features/home/domain/usecases/store_session_interactor.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/usecase/get_identity_cache_on_web_interactor.dart';
import 'package:tmail_ui_user/features/labels/presentation/label_controller.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authenticated_account_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_authentication_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_oidc_user_info_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_stored_oidc_configuration_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/get_token_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/update_account_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/create_default_mailbox_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/clear_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/create_new_default_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/create_new_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/delete_multiple_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/get_all_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/mark_as_mailbox_read_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/move_folder_content_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/move_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/refresh_all_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/rename_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/subaddressing_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/subscribe_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/usecases/subscribe_multiple_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_controller.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/mailbox_app_bar.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_view.dart'
    as mobile_mailbox_view;
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_view_web.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_categories.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_collection.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree_builder.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/widgets/sidebar/sidebar_mailbox_item.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/usecases/verify_name_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/model/spam_report_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/linagora_ecosystem/linagora_ecosystem.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_recent_search_latest_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_stored_email_sort_order_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/providers/active_ecosystem_provider.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/quick_search_email_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_composer_cache_by_id_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_email_drafts_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/save_recent_search_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/store_email_sort_order_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/app_grid_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/search_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/spam_report_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/mailbox_dashboard_view_web.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/desktop_dashboard_route_body.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart'
 if (dart.library.html) 'package:tmail_ui_user/features/network_connection/presentation/web_network_connection_controller.dart';
import 'package:tmail_ui_user/features/paywall/presentation/paywall_launcher.dart';
import 'package:tmail_ui_user/features/paywall/presentation/providers/premium_cta_provider.dart';
import 'package:tmail_ui_user/features/quotas/domain/use_case/get_quotas_interactor.dart';
import 'package:tmail_ui_user/features/quotas/presentation/quotas_controller.dart';
import 'package:tmail_ui_user/features/quotas/presentation/widget/quotas_banner_widget.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/delete_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/get_all_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/store_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/update_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/load_more_emails_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/clean_and_get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/empty_spam_folder_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/load_more_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/mark_as_multiple_email_read_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/mark_as_star_multiple_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/move_multiple_email_to_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/refresh_changes_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_more_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/app_bar/mobile_app_bar_thread_widget.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_view.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/cozy/inside_cozy_provider.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_user_info_notifier.dart';
import 'package:tmail_ui_user/main/utils/email_receive_manager.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/email_fixtures.dart';
import '../../../../fixtures/mailbox_fixtures.dart';
import '../../../../fixtures/recording_paywall_launcher.dart';
import '../../../../fixtures/session_fixtures.dart';
import '../../../../fixtures/widget_fixtures.dart';
import 'mailbox_dashboard_view_widget_test.mocks.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
// MailboxController listens to it to reload the folders once the internet is back
Stream<void> mockInternetRestored() => const Stream<void>.empty();
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
  #onInternetRestored: mockInternetRestored,
};

class _TestEcosystemNotifier extends Notifier<LinagoraEcosystem?> {
  final LinagoraEcosystem? Function() _initialValue;

  _TestEcosystemNotifier(this._initialValue);

  @override
  LinagoraEcosystem? build() => _initialValue();

  void setEcosystem(LinagoraEcosystem? ecosystem) {
    state = ecosystem;
  }
}

@GenerateNiceMocks([
  MockSpec<MoveToMailboxInteractor>(),
  MockSpec<MarkAsStarEmailInteractor>(),
  MockSpec<MarkAsEmailReadInteractor>(),
  MockSpec<DeleteEmailPermanentlyInteractor>(),
  MockSpec<MarkAsMailboxReadInteractor>(),
  MockSpec<GetAllComposerCacheInteractor>(),
  MockSpec<MarkAsMultipleEmailReadInteractor>(),
  MockSpec<MarkAsStarMultipleEmailInteractor>(),
  MockSpec<MoveMultipleEmailToMailboxInteractor>(),
  MockSpec<DeleteMultipleEmailsPermanentlyInteractor>(),
  MockSpec<GetEmailByIdInteractor>(),
  MockSpec<SendEmailInteractor>(),
  MockSpec<StoreSendingEmailInteractor>(),
  MockSpec<UpdateSendingEmailInteractor>(),
  MockSpec<GetAllSendingEmailInteractor>(),
  MockSpec<StoreSessionInteractor>(),
  MockSpec<EmptySpamFolderInteractor>(),
  MockSpec<DeleteSendingEmailInteractor>(),
  MockSpec<UnsubscribeEmailInteractor>(),
  MockSpec<RestoredDeletedMessageInteractor>(),
  MockSpec<GetRestoredDeletedMessageInterator>(),
  MockSpec<BuildContext>(),
  MockSpec<RemoveEmailDraftsInteractor>(),
  MockSpec<EmailReceiveManager>(),
  MockSpec<DownloadController>(fallbackGenerators: fallbackGenerators),
  MockSpec<AppGridDashboardController>(fallbackGenerators: fallbackGenerators),
  MockSpec<SpamReportController>(fallbackGenerators: fallbackGenerators),
  MockSpec<LabelController>(fallbackGenerators: fallbackGenerators),
  MockSpec<NetworkConnectionController>(fallbackGenerators: fallbackGenerators),
  MockSpec<QuickSearchEmailInteractor>(),
  MockSpec<SaveRecentSearchInteractor>(),
  MockSpec<GetAllRecentSearchLatestInteractor>(),
  MockSpec<StoreEmailSortOrderInteractor>(),
  MockSpec<GetStoredEmailSortOrderInteractor>(),
  MockSpec<GetSessionInteractor>(),
  MockSpec<GetAuthenticatedAccountInteractor>(),
  MockSpec<UpdateAccountCacheInteractor>(),
  MockSpec<GetOidcUserInfoInteractor>(),
  MockSpec<CreateNewMailboxInteractor>(),
  MockSpec<DeleteMultipleMailboxInteractor>(),
  MockSpec<RenameMailboxInteractor>(),
  MockSpec<MoveMailboxInteractor>(),
  MockSpec<SubscribeMailboxInteractor>(),
  MockSpec<SubscribeMultipleMailboxInteractor>(),
  MockSpec<SubaddressingInteractor>(),
  MockSpec<CreateDefaultMailboxInteractor>(),
  MockSpec<MoveFolderContentInteractor>(),
  MockSpec<TreeBuilder>(),
  MockSpec<VerifyNameInteractor>(),
  MockSpec<GetAllMailboxInteractor>(),
  MockSpec<RefreshAllMailboxInteractor>(),
  MockSpec<GetEmailsInMailboxInteractor>(),
  MockSpec<RefreshChangesEmailsInMailboxInteractor>(),
  MockSpec<LoadMoreEmailsInMailboxInteractor>(),
  MockSpec<SearchEmailInteractor>(),
  MockSpec<SearchMoreEmailInteractor>(),
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<RemoveAllComposerCacheInteractor>(),
  MockSpec<RemoveComposerCacheByIdInteractor>(),
  MockSpec<GetAllIdentitiesInteractor>(),
  MockSpec<GetQuotasInteractor>(),
  MockSpec<ToastManager>(),
  MockSpec<TwakeAppManager>(),
  MockSpec<GetIdentityCacheOnWebInteractor>(),
  MockSpec<ComposerManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<CleanAndGetEmailsInMailboxInteractor>(),
  MockSpec<ClearMailboxInteractor>(),
  MockSpec<GetAuthenticationInfoInteractor>(),
  MockSpec<GetStoredOidcConfigurationInteractor>(),
  MockSpec<GetTokenOIDCInteractor>(),
])
void main() {
  final moveToMailboxInteractor = MockMoveToMailboxInteractor();
  final deleteEmailPermanentlyInteractor = MockDeleteEmailPermanentlyInteractor();
  final markAsMailboxReadInteractor = MockMarkAsMailboxReadInteractor();
  final getAllComposerCacheInteractor = MockGetAllComposerCacheInteractor();
  final getIdentityCacheOnWebInteractor = MockGetIdentityCacheOnWebInteractor();
  final markAsEmailReadInteractor = MockMarkAsEmailReadInteractor();
  final markAsStarEmailInteractor = MockMarkAsStarEmailInteractor();
  final markAsMultipleEmailReadInteractor = MockMarkAsMultipleEmailReadInteractor();
  final markAsStarMultipleEmailInteractor = MockMarkAsStarMultipleEmailInteractor();
  final moveMultipleEmailToMailboxInteractor = MockMoveMultipleEmailToMailboxInteractor();
  final deleteMultipleEmailsPermanentlyInteractor = MockDeleteMultipleEmailsPermanentlyInteractor();
  final getEmailByIdInteractor = MockGetEmailByIdInteractor();
  final cleanAndGetEmailsInMailboxInteractor = MockCleanAndGetEmailsInMailboxInteractor();
  final sendEmailInteractor = MockSendEmailInteractor();
  final storeSendingEmailInteractor = MockStoreSendingEmailInteractor();
  final updateSendingEmailInteractor = MockUpdateSendingEmailInteractor();
  final getAllSendingEmailInteractor = MockGetAllSendingEmailInteractor();
  final storeSessionInteractor = MockStoreSessionInteractor();
  final emptySpamFolderInteractor = MockEmptySpamFolderInteractor();
  final deleteSendingEmailInteractor = MockDeleteSendingEmailInteractor();
  final unsubscribeEmailInteractor = MockUnsubscribeEmailInteractor();
  final restoreDeletedMessageInteractor = MockRestoredDeletedMessageInteractor();
  final getRestoredDeletedMessageInteractor = MockGetRestoredDeletedMessageInterator();

  final removeEmailDraftsInteractor = MockRemoveEmailDraftsInteractor();
  final emailReceiveManager = MockEmailReceiveManager();
  final downloadController = MockDownloadController();
  final appGridDashboardController = MockAppGridDashboardController();
  final spamReportController = MockSpamReportController();
  final labelController = MockLabelController();
  final networkConnectionController = MockNetworkConnectionController();
  var internetRestored = StreamController<void>.broadcast();

  final quickSearchEmailInteractor = MockQuickSearchEmailInteractor();
  final saveRecentSearchInteractor = MockSaveRecentSearchInteractor();
  final getAllRecentSearchLatestInteractor = MockGetAllRecentSearchLatestInteractor();
  final storeEmailSortOrderInteractor = MockStoreEmailSortOrderInteractor();
  final getStoredEmailSortOrderInteractor = MockGetStoredEmailSortOrderInteractor();

  final cachingManager = MockCachingManager();
  final languageCacheManager = MockLanguageCacheManager();
  final authorizationInterceptors = MockAuthorizationInterceptors();
  final dynamicUrlInterceptors = MockDynamicUrlInterceptors();
  final deleteCredentialInteractor = MockDeleteCredentialInteractor();
  final logoutOidcInteractor = MockLogoutOidcInteractor();
  final deleteAuthorityOidcInteractor = MockDeleteAuthorityOidcInteractor();
  final appToast = MockAppToast();
  final toastManager = MockToastManager();
  final mockTwakeAppManager = MockTwakeAppManager();
  final imagePaths = ImagePaths();
  final responsiveUtils = MockResponsiveUtils();
  final uuid = MockUuid();

  final getSessionInteractor = MockGetSessionInteractor();
  final getAuthenticatedAccountInteractor = MockGetAuthenticatedAccountInteractor();
  final updateAccountCacheInteractor = MockUpdateAccountCacheInteractor();
  final getOidcUserInfoInteractor = MockGetOidcUserInfoInteractor();

  final createNewMailboxInteractor = MockCreateNewMailboxInteractor();
  final deleteMultipleMailboxInteractor = MockDeleteMultipleMailboxInteractor();
  final renameMailboxInteractor = MockRenameMailboxInteractor();
  final moveMailboxInteractor = MockMoveMailboxInteractor();
  final subscribeMailboxInteractor = MockSubscribeMailboxInteractor();
  final subscribeMultipleMailboxInteractor = MockSubscribeMultipleMailboxInteractor();
  final subaddressingInteractor = MockSubaddressingInteractor();
  final createDefaultMailboxInteractor = MockCreateDefaultMailboxInteractor();
  final moveFolderContentInteractor = MockMoveFolderContentInteractor();
  final treeBuilder = MockTreeBuilder();
  final verifyNameInteractor = MockVerifyNameInteractor();
  final getAllMailboxInteractor = MockGetAllMailboxInteractor();
  final refreshAllMailboxInteractor = MockRefreshAllMailboxInteractor();
  final removeAllComposerCacheInteractor = MockRemoveAllComposerCacheInteractor();
  final removeComposerCacheByIdInteractor = MockRemoveComposerCacheByIdInteractor();
  final getAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
  final clearMailboxInteractor = MockClearMailboxInteractor();
  final composerManager = MockComposerManager();
  final getAuthenticationInfoInteractor = MockGetAuthenticationInfoInteractor();
  final getStoredOidcConfigurationInteractor = MockGetStoredOidcConfigurationInteractor();
  final getTokenOIDCInteractor = MockGetTokenOIDCInteractor();

  final getEmailsInMailboxInteractor = MockGetEmailsInMailboxInteractor();
  final refreshChangesEmailsInMailboxInteractor = MockRefreshChangesEmailsInMailboxInteractor();
  final loadMoreEmailsInMailboxInteractor = MockLoadMoreEmailsInMailboxInteractor();
  final searchEmailInteractor = MockSearchEmailInteractor();
  final searchMoreEmailInteractor = MockSearchMoreEmailInteractor();

  final getQuotasInteractor = MockGetQuotasInteractor();

  late MailboxDashBoardController mailboxDashboardController;
  late SearchController searchController;
  late MailboxController mailboxController;
  late ThreadController threadController;
  late QuotasController quotasController;
  LinagoraEcosystem? initialTestEcosystem;
  ProviderContainer? currentTestProviderContainer;
  var testPaywallLauncher = RecordingPaywallLauncher();
  late final NotifierProvider<_TestEcosystemNotifier, LinagoraEcosystem?>
      testEcosystemProvider;

  testEcosystemProvider = NotifierProvider(
    () => _TestEcosystemNotifier(() => initialTestEcosystem),
  );

  Widget makeTestableWidget({
    required Widget child,
    bool canOpenSettings = true,
    FutureOr<bool> insideCozy = true,
  }) {
    return ProviderScope(
      overrides: [
        shownAccountCapabilitiesProvider.overrideWithValue(ShownAccountCapabilities.of(
          canOpenSettings
              ? null
              : ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        )),
        paywallLauncherProvider.overrideWithValue(testPaywallLauncher),
        insideCozyProvider.overrideWith((ref) => insideCozy),
        activeEcosystemProvider.overrideWith((ref, _) {
          final ecosystem = ref.watch(testEcosystemProvider);
          return ecosystem == null
              ? const EcosystemUnavailable(
                  EcosystemUnavailableReason.loadFailed,
                )
              : EcosystemAvailable(ecosystem);
        }),
      ],
      child: GetMaterialApp(
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: LocalizationService.supportedLocales,
        locale: LocalizationService.defaultLocale,
        home: Scaffold(body: child),
      ),
    );
  }

  void arrangeSidebarMenu() {
    when(
      mailboxDashboardController
          .appGridDashboardController.listLinagoraApp,
    ).thenReturn(RxList([]));
    when(
      createDefaultMailboxInteractor.execute(any, any, any),
    ).thenAnswer(
      (_) => Stream.value(Right(CreateDefaultMailboxAllSuccess([]))),
    );
    when(uuid.v1()).thenReturn('dab123456789');
  }

  Session createPremiumSession() {
    final saasCapability = SaaSAccountCapability(canUpgrade: true);
    return Session(
      {SessionExtensions.linagoraSaaSCapability: saasCapability},
      {
        AccountFixtures.aliceAccountId: Account(
          AccountName('alice@domain.tld'),
          true,
          false,
          {SessionExtensions.linagoraSaaSCapability: saasCapability},
        ),
      },
      {
        SessionExtensions.linagoraSaaSCapability:
            AccountFixtures.aliceAccountId,
      },
      UserName('alice@domain.tld'),
      Uri.parse('https://domain.tld/jmap'),
      Uri.parse('https://domain.tld/download'),
      Uri.parse('https://domain.tld/upload'),
      Uri.parse('https://domain.tld/events'),
      jmap.State('premium-session'),
    );
  }

  void arrangeIncreaseSpaceAvailable() {
    arrangeSidebarMenu();
    mailboxDashboardController.sessionCurrent = createPremiumSession();
    mailboxDashboardController.accountId.value =
        AccountFixtures.aliceAccountId;
    mailboxDashboardController.ownEmailAddress.value = 'alice@domain.tld';
    mailboxDashboardController.octetsQuota.value = _storageQuota(
      used: 1,
      hardLimit: 100,
      warnLimit: 90,
    );
  }

  void cachePaywallUrlTemplate(String? template) {
    initialTestEcosystem = template == null
        ? null
        : LinagoraEcosystem.deserialize({'paywallUrlTemplate': template});
    currentTestProviderContainer
        ?.read(testEcosystemProvider.notifier)
        .setEcosystem(initialTestEcosystem);
  }

  Future<ProviderContainer> pumpWebMailbox(WidgetTester tester) async {
    PlatformInfo.isTestingForWeb = true;
    addTearDown(() => PlatformInfo.isTestingForWeb = false);
    if (!dotenv.isInitialized) {
      dotenv.testLoad(mergeWith: {'PLATFORM': 'other'});
    }
    addTearDown(() => WidgetFixtures.resetResponsive(tester));
    await WidgetFixtures.pumpResponsiveWidget(
      tester,
      makeTestableWidget(child: MailboxView()),
      logicalSize: const Size(1920, 1080),
      platform: TargetPlatform.macOS,
    );

    final providerContainer = ProviderScope.containerOf(
      tester.element(find.byType(MailboxView)),
    );
    currentTestProviderContainer = providerContainer;
    providerContainer.read(workplaceFqdnUserInfoProvider.notifier).setFqdn(null);
    await tester.pump();
    return providerContainer;
  }

  group('MailboxDashboardView', () {
    void registerMockDependencies() {
      Get.put<RemoveEmailDraftsInteractor>(removeEmailDraftsInteractor);
      Get.put<EmailReceiveManager>(emailReceiveManager);
      Get.put<DownloadController>(downloadController);
      Get.put<AppGridDashboardController>(appGridDashboardController);
      Get.put<SpamReportController>(spamReportController);
      Get.put<LabelController>(labelController);
      // MailboxController listens to the label list once it is ready
      when(labelController.labels).thenReturn(RxList());
      // One stream per test: a controller left from an earlier test must not hear this one.
      internetRestored = StreamController<void>.broadcast();
      addTearDown(internetRestored.close);
      when(networkConnectionController.onInternetRestored)
          .thenAnswer((_) => internetRestored.stream);
      Get.put<NetworkConnectionController>(networkConnectionController);
      Get.put<CachingManager>(cachingManager);
      Get.put<LanguageCacheManager>(languageCacheManager);
      Get.put<AuthorizationInterceptors>(authorizationInterceptors);
      Get.put<AuthorizationInterceptors>(
        authorizationInterceptors,
        tag: BindingTag.isolateTag,
      );
      Get.put<DynamicUrlInterceptors>(dynamicUrlInterceptors);
      Get.put<DeleteCredentialInteractor>(deleteCredentialInteractor);
      Get.put<LogoutOidcInteractor>(logoutOidcInteractor);
      Get.put<DeleteAuthorityOidcInteractor>(deleteAuthorityOidcInteractor);
      Get.put<AppToast>(appToast);
      Get.put<ToastManager>(toastManager);
      Get.put<TwakeAppManager>(mockTwakeAppManager);
      Get.put<ImagePaths>(imagePaths);
      Get.put<ResponsiveUtils>(responsiveUtils);
      Get.put<Uuid>(uuid);
      Get.put<GetSessionInteractor>(getSessionInteractor);
      Get.put<GetAuthenticatedAccountInteractor>(getAuthenticatedAccountInteractor);
      Get.put<UpdateAccountCacheInteractor>(updateAccountCacheInteractor);
      Get.put<GetOidcUserInfoInteractor>(getOidcUserInfoInteractor);
      Get.put<GetAllIdentitiesInteractor>(getAllIdentitiesInteractor);
      Get.put<ClearMailboxInteractor>(clearMailboxInteractor);
      Get.put<RemoveAllComposerCacheInteractor>(removeAllComposerCacheInteractor);
      Get.put<RemoveComposerCacheByIdInteractor>(removeComposerCacheByIdInteractor);
      Get.put<ComposerManager>(composerManager);
      Get.put<GetAuthenticationInfoInteractor>(getAuthenticationInfoInteractor);
      Get.put<GetStoredOidcConfigurationInteractor>(getStoredOidcConfigurationInteractor);
      Get.put<GetTokenOIDCInteractor>(getTokenOIDCInteractor);

      when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      final isLabelSettingEnabled = RxBool(false);
      when(labelController.isLabelSettingEnabled).thenReturn(isLabelSettingEnabled);

      searchController = SearchController(
        quickSearchEmailInteractor,
        saveRecentSearchInteractor,
        getAllRecentSearchLatestInteractor
      );
      Get.put(searchController);
    }

    void createDashboardController() {
      ActiveAccountSourceFixtures.putShowing(null);
      mailboxDashboardController = MailboxDashBoardController(
        moveToMailboxInteractor,
        deleteEmailPermanentlyInteractor,
        markAsMailboxReadInteractor,
        getAllComposerCacheInteractor,
        getIdentityCacheOnWebInteractor,
        markAsEmailReadInteractor,
        markAsStarEmailInteractor,
        markAsMultipleEmailReadInteractor,
        markAsStarMultipleEmailInteractor,
        moveMultipleEmailToMailboxInteractor,
        deleteMultipleEmailsPermanentlyInteractor,
        getEmailByIdInteractor,
        sendEmailInteractor,
        storeSendingEmailInteractor,
        updateSendingEmailInteractor,
        getAllSendingEmailInteractor,
        storeSessionInteractor,
        emptySpamFolderInteractor,
        deleteSendingEmailInteractor,
        unsubscribeEmailInteractor,
        restoreDeletedMessageInteractor,
        getRestoredDeletedMessageInteractor,
        removeAllComposerCacheInteractor,
        removeComposerCacheByIdInteractor,
        getAllIdentitiesInteractor,
        clearMailboxInteractor,
        storeEmailSortOrderInteractor,
        getStoredEmailSortOrderInteractor,
      );
      Get.put(mailboxDashboardController);
      mailboxDashboardController.onReady();
    }

    void createScreenControllers() {
      mailboxController = MailboxController(
        createNewMailboxInteractor,
        deleteMultipleMailboxInteractor,
        renameMailboxInteractor,
        moveMailboxInteractor,
        subscribeMailboxInteractor,
        subscribeMultipleMailboxInteractor,
        subaddressingInteractor,
        createDefaultMailboxInteractor,
        moveFolderContentInteractor,
        treeBuilder,
        verifyNameInteractor,
        getAllMailboxInteractor,
        refreshAllMailboxInteractor
      );
      Get.put(mailboxController);
      // mailboxController.onReady();

      Get.put<SearchEmailInteractor>(searchEmailInteractor);
      Get.put<SearchMoreEmailInteractor>(searchMoreEmailInteractor);
      threadController = ThreadController(
        getEmailsInMailboxInteractor,
        refreshChangesEmailsInMailboxInteractor,
        loadMoreEmailsInMailboxInteractor,
        getEmailByIdInteractor,
        cleanAndGetEmailsInMailboxInteractor,
      );
      Get.put(threadController);

      quotasController = QuotasController(getQuotasInteractor);
      Get.put(quotasController);
    }

    setUp(() {
      Get.testMode = true;
      initialTestEcosystem = null;
      currentTestProviderContainer = null;
      testPaywallLauncher = RecordingPaywallLauncher();

      registerMockDependencies();
      createDashboardController();
      createScreenControllers();

      mailboxDashboardController.sessionCurrent = SessionFixtures.aliceSession;
      mailboxDashboardController.filterMessageOption.value = FilterMessageOption.all;
      mailboxDashboardController.accountId.value = AccountFixtures.aliceAccountId;
      Get.find<ActiveAccountWriter>().applySession(SessionFixtures.aliceSession);
    });

    testWidgets('MailboxController loads the folders of the shown account when it changes',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());

      (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource).show(DelegationFixtures.bobAccountId);

      expect(mailboxController.accountId, DelegationFixtures.bobAccountId);
      verify(getAllMailboxInteractor.execute(any, DelegationFixtures.bobAccountId)).called(1);
    });

    testWidgets('MailboxController loads the folders again when the internet is back after a failed load',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      // The mock is shared: the next test must not start with a failing load.
      addTearDown(() => reset(getAllMailboxInteractor));
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer(
        (_) => Stream.value(Left(GetAllMailboxFailure(StateError('load failed')))),
      );
      mailboxController.refreshAllMailbox();
      await tester.pump();
      clearInteractions(getAllMailboxInteractor);

      internetRestored.add(null);
      await tester.pump();

      verify(getAllMailboxInteractor.execute(any, any)).called(1);
    });

    testWidgets('MailboxController does not load the folders again when the internet is back after a failed load then a successful one',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      addTearDown(() {
        reset(getAllMailboxInteractor);
        clearInteractions(treeBuilder);
        clearInteractions(createDefaultMailboxInteractor);
      });
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer(
        (_) => Stream.value(Left(GetAllMailboxFailure(StateError('load failed')))),
      );
      mailboxController.refreshAllMailbox();
      await tester.pump();
      arrangeSidebarMenu();
      when(
        treeBuilder.generateMailboxTreeInUI(
          allMailboxes: anyNamed('allMailboxes'),
          currentCollection: anyNamed('currentCollection'),
          mailboxIdSelected: anyNamed('mailboxIdSelected'),
          mailboxIdExpanded: anyNamed('mailboxIdExpanded'),
        ),
      ).thenAnswer((_) async => MailboxCollection.empty());
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer(
        (_) => Stream.value(Right(GetAllMailboxSuccess(
          mailboxList: const [],
          currentMailboxState: null,
        ))),
      );
      mailboxController.refreshAllMailbox();
      await tester.pump();
      clearInteractions(getAllMailboxInteractor);

      internetRestored.add(null);
      await tester.pump();

      verifyNever(getAllMailboxInteractor.execute(any, any));
    });

    testWidgets('MailboxController does not load the folders again when the internet is back and nothing failed',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());
      mailboxController.refreshAllMailbox();
      await tester.pump();
      clearInteractions(getAllMailboxInteractor);

      internetRestored.add(null);
      await tester.pump();

      verifyNever(getAllMailboxInteractor.execute(any, any));
    });

    testWidgets('mailbox selection is hidden while email search is active',
        (tester) async {
      // Flush the MailboxController.onReady scheduled by Get.put in setUp so it
      // runs on the live controller instead of leaking a post-frame callback
      // that fires (on a disposed ScrollController) inside the next widget test.
      await tester.pumpWidget(const SizedBox());

      final inbox = MailboxFixtures.inboxMailbox.toPresentationMailbox();
      mailboxDashboardController.selectedMailbox.value = inbox;

      expect(mailboxDashboardController.selectedMailboxForDisplay, inbox);

      searchController.activateSimpleSearch();

      expect(mailboxDashboardController.selectedMailboxForDisplay, isNull);
      expect(mailboxDashboardController.selectedMailbox.value, inbox);

      searchController.disableAllSearchEmail();
      // resetSearchResultSession invalidates Riverpod providers, which the
      // ProviderScheduler refreshes via a zero-duration Timer. Pump with a
      // duration so the fake clock elapses and fires it before the test
      // framework verifies no timers are pending.
      await tester.pump(const Duration(milliseconds: 1));

      expect(mailboxDashboardController.selectedMailboxForDisplay, inbox);
      expect(mailboxDashboardController.selectedMailbox.value, inbox);
    });

    group('Quota banner premium CTA', () {
      void arrangeQuotaBanner() {
        arrangeIncreaseSpaceAvailable();
        mailboxDashboardController.octetsQuota.value = _storageQuota(
          used: 91,
          hardLimit: 100,
          warnLimit: 90,
        );
        quotasController.isBannerEnabled.value = true;
      }

      Future<ProviderContainer> pumpQuotaBanner(
        WidgetTester tester, {
        bool isWeb = true,
      }) async {
        await tester.pumpWidget(const SizedBox());
        PlatformInfo.isTestingForWeb = isWeb;
        await tester.pumpWidget(
          makeTestableWidget(child: QuotasBannerWidget()),
        );
        await tester.pump();
        final providerContainer = ProviderScope.containerOf(
          tester.element(find.byType(QuotasBannerWidget)),
        );
        currentTestProviderContainer = providerContainer;
        return providerContainer;
      }

      String manageMyStorageLabel(WidgetTester tester) {
        return AppLocalizations.of(
          tester.element(find.byType(QuotasBannerWidget)),
        ).manageMyStorage;
      }

      tearDown(() => PlatformInfo.isTestingForWeb = false);

      testWidgets('hides CTA when no paywall is available', (tester) async {
        arrangeQuotaBanner();
        await pumpQuotaBanner(tester);

        expect(find.text(manageMyStorageLabel(tester)), findsNothing);
      });

      testWidgets('hides the banner as soon as it is dismissed',
          (tester) async {
        arrangeQuotaBanner();
        cachePaywallUrlTemplate('https://domain.tld/premium');
        await pumpQuotaBanner(tester);

        expect(find.byType(DefaultCloseButtonWidget), findsOneWidget);

        await tester.tap(find.byType(DefaultCloseButtonWidget));
        await tester.pump();

        expect(find.byType(DefaultCloseButtonWidget), findsNothing);
        expect(find.text(manageMyStorageLabel(tester)), findsNothing);
      });

      testWidgets('keeps CTA hidden on non-web platforms', (tester) async {
        arrangeQuotaBanner();
        cachePaywallUrlTemplate('https://domain.tld/premium');
        await pumpQuotaBanner(tester, isWeb: false);

        expect(find.text(manageMyStorageLabel(tester)), findsNothing);
      });

      testWidgets('reacts to Workplace FQDN changes', (tester) async {
        arrangeQuotaBanner();
        final container = await pumpQuotaBanner(tester);

        expect(find.text(manageMyStorageLabel(tester)), findsNothing);

        container
            .read(workplaceFqdnUserInfoProvider.notifier)
            .setFqdn('workplace.domain.tld');
        await tester.pump();

        expect(find.text(manageMyStorageLabel(tester)), findsOneWidget);

        container.read(workplaceFqdnUserInfoProvider.notifier).setFqdn(null);
        await tester.pump();

        expect(find.text(manageMyStorageLabel(tester)), findsNothing);
      });

      testWidgets('uses the visible ecosystem paywall and rechecks on click',
          (tester) async {
        arrangeQuotaBanner();
        final paywallLauncher = RecordingPaywallLauncher();
        testPaywallLauncher = paywallLauncher;
        await pumpQuotaBanner(tester);

        expect(find.text(manageMyStorageLabel(tester)), findsNothing);

        cachePaywallUrlTemplate('https://domain.tld/premium');
        await tester.pump();

        expect(find.text(manageMyStorageLabel(tester)), findsOneWidget);

        await tester.tap(find.text(manageMyStorageLabel(tester)));
        await tester.pump();

        expect(paywallLauncher.launchCount, 1);
        expect(
          paywallLauncher.launchedDestination,
          Uri.parse('https://domain.tld/premium'),
        );

        cachePaywallUrlTemplate(null);
        await tester.tap(find.text(manageMyStorageLabel(tester)));

        expect(paywallLauncher.launchCount, 1);

        await tester.pump();
        expect(find.text(manageMyStorageLabel(tester)), findsNothing);
      });

      testWidgets('re-resolves the destination with the current identity',
          (tester) async {
        arrangeQuotaBanner();
        final paywallLauncher = RecordingPaywallLauncher();
        testPaywallLauncher = paywallLauncher;
        cachePaywallUrlTemplate(
          'https://domain.tld/{localPart}/premium',
        );
        await pumpQuotaBanner(tester);

        expect(find.text(manageMyStorageLabel(tester)), findsOneWidget);

        mailboxDashboardController.ownEmailAddress.value =
            'bob@domain.tld';
        await tester.tap(find.text(manageMyStorageLabel(tester)));

        expect(
          paywallLauncher.launchedDestination,
          Uri.parse('https://domain.tld/bob/premium'),
        );
      });
    });

    group('DesktopDashboardRouteBody', () {
      const threadListKey = Key('desktop_thread_list_stub');

      Future<void> pumpRouteBody(
        WidgetTester tester,
        DashboardRoutes route,
      ) async {
        await tester.pumpWidget(
          makeTestableWidget(
            child: DesktopDashboardRouteBody(
              route: route,
              threadListBuilder: (_) =>
                  const SizedBox(key: threadListKey),
            ),
          ),
        );
        await tester.pump();
      }

      testWidgets(
        'renders the inline thread list for the residual searchEmail route',
        (tester) async {
          await pumpRouteBody(tester, DashboardRoutes.searchEmail);

          expect(find.byKey(threadListKey), findsOneWidget);
        },
      );

      testWidgets(
        'renders the inline thread list for the thread route',
        (tester) async {
          await pumpRouteBody(tester, DashboardRoutes.thread);

          expect(find.byKey(threadListKey), findsOneWidget);
        },
      );

      testWidgets(
        'does not render the thread list for non-list routes',
        (tester) async {
          await pumpRouteBody(tester, DashboardRoutes.waiting);

          expect(find.byKey(threadListKey), findsNothing);
        },
      );
    });

    group('Settings entries', () {
      Future<void> pumpDesktopDashboard(
        WidgetTester tester, {
        required bool canOpenSettings,
        FutureOr<bool> insideCozy = true,
      }) async {
        addTearDown(() => WidgetFixtures.resetResponsive(tester));
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));
        mailboxDashboardController.vacationResponse.value = VacationResponse(
          isEnabled: true,
          fromDate: UTCDate(DateTime.now().subtract(const Duration(days: 1))),
        );

        await tester.pumpWidget(makeTestableWidget(
          child: MailboxDashBoardView(),
          canOpenSettings: canOpenSettings,
          insideCozy: insideCozy,
        ));
        await tester.pump();
      }

      Future<void> pumpMobileMailboxView(WidgetTester tester, {required bool canOpenSettings}) async {
        mailboxDashboardController.sessionCurrent = SessionFixtures.aliceSession;
        addTearDown(() => WidgetFixtures.resetResponsive(tester));
        await WidgetFixtures.pumpResponsiveWidget(
          tester,
          makeTestableWidget(child: MailboxView(), canOpenSettings: canOpenSettings),
          logicalSize: const Size(400, 800),
          platform: TargetPlatform.android,
        );
      }

      testWidgets('the mobile mailbox bar shows the avatar that opens Settings while Settings can open', (tester) async {
        arrangeSidebarMenu();
        await pumpMobileMailboxView(tester, canOpenSettings: true);

        expect(find.byKey(const ValueKey(UiKeys.userAvatar)), findsOneWidget);
        expect(
          tester.widget<MailboxAppBar>(find.byType(MailboxAppBar)).openSettingsAction,
          mailboxDashboardController.goToSettings,
        );

        WidgetFixtures.resetResponsive(tester);
      });

      testWidgets('the mobile mailbox bar hides the avatar while Settings cannot open', (tester) async {
        arrangeSidebarMenu();
        await pumpMobileMailboxView(tester, canOpenSettings: false);

        expect(find.byType(MailboxAppBar), findsOneWidget);
        expect(find.byKey(const ValueKey(UiKeys.userAvatar)), findsNothing);

        WidgetFixtures.resetResponsive(tester);
      });

      testWidgets('the mobile mailbox bar shows the app grid once the apps load after it is built', (tester) async {
        arrangeSidebarMenu();
        final linagoraApps = RxList<AppLinagoraEcosystem>();
        when(mailboxDashboardController.appGridDashboardController.listLinagoraApp).thenReturn(linagoraApps);
        await pumpMobileMailboxView(tester, canOpenSettings: true);
        expect(find.byKey(const ValueKey(UiKeys.toggleAppGridButton)), findsNothing);

        linagoraApps.add(LinagoraApp(appUri: Uri.parse('https://app.example.com'), appName: 'App'));
        await tester.pump();

        expect(find.byKey(const ValueKey(UiKeys.toggleAppGridButton)), findsOneWidget);

        WidgetFixtures.resetResponsive(tester);
      });

      for (final (canOpenSettings, actionTypes) in [
        (true, [ProfileSettingActionType.manageAccount, ProfileSettingActionType.signOut]),
        (false, [ProfileSettingActionType.signOut]),
      ]) {
        final offered = actionTypes.map((type) => type.name).join(' and ');
        final settingsState = canOpenSettings ? 'can' : 'cannot';

        testWidgets('the Cozy avatar menu offers $offered while Settings $settingsState open', (tester) async {
          await tester.pumpWidget(makeTestableWidget(
            child: Portal(child: CozyProfileSettingIcon()),
            canOpenSettings: canOpenSettings,
          ));
          await tester.pump();

          expect(tester.widget<ProfileSettingIcon>(find.byType(ProfileSettingIcon)).settingActionTypes, actionTypes);
        });
      }

      for (final (workplaceState, insideCozy) in <(String, FutureOr<bool>)>[
        ('inside Twake Workplace', true),
        ('before the Twake Workplace check completes', Completer<bool>().future),
      ]) {
        testWidgets('the desktop dashboard hides the stand-alone account menu $workplaceState', (tester) async {
          when(responsiveUtils.isDesktop(any)).thenReturn(true);
          addTearDown(() => when(responsiveUtils.isDesktop(any)).thenReturn(false));

          await pumpDesktopDashboard(tester, canOpenSettings: true, insideCozy: insideCozy);

          expect(
            find.byWidgetPredicate((widget) => widget is HideInsideCozyWidget && widget.child is DashboardNavigationBar),
            findsOneWidget,
          );
          expect(find.byType(DashboardNavigationBar), findsNothing);
          expect(find.byType(StandaloneAccountAvatarMenu), findsNothing);

          WidgetFixtures.resetResponsive(tester);
        });
      }

      testWidgets('the vacation banner of the email list links to the vacation settings while Settings can open', (tester) async {
        await pumpDesktopDashboard(tester, canOpenSettings: true);

        expect(find.byType(VacationNotificationMessageWidget), findsOneWidget);
        expect(find.text('Vacation setting'), findsOneWidget);

        WidgetFixtures.resetResponsive(tester);
      });

      testWidgets('the email list does not show my vacation banner while a delegated mailbox is shown',
          (tester) async {
        await pumpDesktopDashboard(tester, canOpenSettings: false);

        expect(find.byType(VacationNotificationMessageWidget), findsNothing);

        WidgetFixtures.resetResponsive(tester);
      });

      for (final (accountState, canOpenSettings, hasVault, expected) in [
        ('my own account with the deleted messages vault is shown', true, true, findsOneWidget),
        ('my own account without the deleted messages vault is shown', true, false, findsNothing),
        ('a delegated account is shown', false, true, findsNothing),
      ]) {
        testWidgets('Trash ${expected == findsNothing ? 'does not offer' : 'offers'} recover deleted messages while $accountState',
            (tester) async {
          mailboxDashboardController.sessionCurrent = hasVault
              ? DelegationFixtures.sessionWithBobCapabilities(
                  const {},
                  myExtraCapabilities: {capabilityDeletedMessagesVault},
                )
              : DelegationFixtures.session();
          (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource)
              .show(DelegationFixtures.aliceAccountId);
          mailboxDashboardController.selectedMailbox.value = PresentationMailbox(
            MailboxId(Id('trash')),
            role: PresentationMailbox.roleTrash,
          );
          mailboxDashboardController.dashboardRoute.value = DashboardRoutes.thread;
          when(responsiveUtils.isDesktop(any)).thenReturn(true);
          addTearDown(() => when(responsiveUtils.isDesktop(any)).thenReturn(false));
          await pumpDesktopDashboard(tester, canOpenSettings: canOpenSettings);

          expect(find.byKey(const Key(UiKeys.recoverDeletedMessagesButton)), expected);

          WidgetFixtures.resetResponsive(tester);
        });
      }
    });

    group('ThreadView', () {
      Future<ProviderContainer> pumpNarrowDashboard(
        WidgetTester tester, {
        bool isTabletLarge = true,
      }) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        addTearDown(() => WidgetFixtures.resetResponsive(tester));
        when(responsiveUtils.isTabletLarge(any)).thenReturn(isTabletLarge);
        addTearDown(() => when(responsiveUtils.isTabletLarge(any)).thenReturn(false));
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * (isTabletLarge ? 1000 : 700), dpi * 800);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        await tester.pumpWidget(makeTestableWidget(child: MailboxDashBoardView(), insideCozy: false));
        await tester.pump();
        final container = ProviderScope.containerOf(tester.element(find.byType(ThreadView)));
        container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
        DelegationFixtures.turnDelegationOn(container);
        await tester.pump();
        return container;
      }

      Future<void> showDelegatedMailbox(WidgetTester tester, ProviderContainer container) async {
        container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);
        await tester.pump();
      }

      final appBarSwitcher = find.descendant(
        of: find.byType(MobileAppBarThreadWidget),
        matching: find.byKey(CompactAccountSwitcher.switcherKey),
      );

      testWidgets(
        'WHEN web viewport is tabletLarge (1000px)\n'
        'the dashboard SHOULD keep the drawer layout without the desktop navigation bar',
      (tester) async {
        await pumpNarrowDashboard(tester);

        expect(find.byType(ThreadView), findsOneWidget);
        expect(find.byType(MobileAppBarThreadWidget), findsOneWidget);
        expect(
          find.byWidgetPredicate((widget) => widget is HideInsideCozyWidget && widget.child is DashboardNavigationBar),
          findsNothing,
        );
      });

      testWidgets(
        'WHEN web viewport is tabletLarge (1000px)\n'
        'AND the own mailbox is shown\n'
        'ThreadView SHOULD show the compact account switcher in the app bar',
      (tester) async {
        await pumpNarrowDashboard(tester);

        expect(appBarSwitcher, findsOneWidget);
        expect(find.byKey(ViewingOwnerBanner.bannerKey), findsNothing);
      });

      testWidgets(
        'WHEN web viewport is tabletLarge (1000px)\n'
        'AND a delegated mailbox is shown\n'
        'ThreadView SHOULD keep the compact account switcher\n'
        'AND SHOULD NOT show the Viewing banner',
      (tester) async {
        final container = await pumpNarrowDashboard(tester);

        await showDelegatedMailbox(tester, container);

        expect(appBarSwitcher, findsOneWidget);
        expect(find.byKey(ViewingOwnerBanner.bannerKey), findsNothing);
      });

      testWidgets(
        'WHEN web viewport is mobile (700px)\n'
        'AND a delegated mailbox is shown\n'
        'ThreadView SHOULD show the compact account switcher\n'
        'AND SHOULD NOT show the Viewing banner',
      (tester) async {
        final container = await pumpNarrowDashboard(tester, isTabletLarge: false);

        await showDelegatedMailbox(tester, container);

        expect(appBarSwitcher, findsOneWidget);
        expect(find.byKey(ViewingOwnerBanner.bannerKey), findsNothing);
      });

      testWidgets(
        'WHEN web viewport is mobile (700px)\n'
        'AND the user taps the compact account switcher\n'
        'the account menu SHOULD open',
      (tester) async {
        await pumpNarrowDashboard(tester, isTabletLarge: false);

        await tester.tap(find.byKey(LinagoraAccountSwitcher.chipKey));
        await tester.pump();

        expect(find.byKey(LinagoraAccountSwitcher.menuKey), findsOneWidget);
      });

      testWidgets(
        'WHEN switch from old mailbox to new mailbox\n'
        'AND old mailbox and new mailbox both have emails\n'
        'ThreadView SHOULD not load emails from the old mailbox',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        final widget = makeTestableWidget(child: MailboxDashBoardView());
        await tester.pumpWidget(widget);

        // Open mailbox Inbox
        final listEmailsOfInbox = <PresentationEmail>[
          EmailFixtures.email1.toPresentationEmail(),
          EmailFixtures.email2.toPresentationEmail(),
          EmailFixtures.email3.toPresentationEmail(),
        ];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.inboxMailbox.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfInbox);

        await tester.pump();

        final threadViewFinder = find.byType(ThreadView);
        expect(threadViewFinder, findsOneWidget);

        final emptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(emptyEmailWidgetFinder, findsNothing);

        final listViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(listViewEmailWidgetFinder, findsOneWidget);

        final emailTile1Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email1.toPresentationEmail().id?.asString}'),);
        expect(emailTile1Finder, findsOneWidget);

        final emailTile2Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email2.toPresentationEmail().id?.asString}'),);
        expect(emailTile2Finder, findsOneWidget);

        final emailTile3Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email3.toPresentationEmail().id?.asString}'),);
        expect(emailTile3Finder, findsOneWidget);

        // Switch to mailbox Folder 1
        final listEmailsOfFolder1 = <PresentationEmail>[
          EmailFixtures.email4.toPresentationEmail(),
          EmailFixtures.email5.toPresentationEmail(),
        ];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.folder1.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfFolder1);

        await tester.pump();

        final folder1EmptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(folder1EmptyEmailWidgetFinder, findsNothing);

        final folder1ListViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(folder1ListViewEmailWidgetFinder, findsOneWidget);

        final emailTile4Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email4.toPresentationEmail().id?.asString}'),);
        expect(emailTile4Finder, findsOneWidget);

        final emailTile5Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email5.toPresentationEmail().id?.asString}'),);
        expect(emailTile5Finder, findsOneWidget);

        expect(emailTile1Finder, findsNothing);
        expect(emailTile2Finder, findsNothing);
        expect(emailTile3Finder, findsNothing);

        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });

      testWidgets(
        'WHEN switch new mailbox\n'
        'AND new mailbox has email\n'
        'ThreadView SHOULD not display empty view',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        final widget = makeTestableWidget(child: MailboxDashBoardView());
        await tester.pumpWidget(widget);

        // Open mailbox Inbox
        final listEmailsOfInbox = <PresentationEmail>[];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.inboxMailbox.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfInbox);

        threadController.consumeState(
          Stream.value(Right(GetAllEmailSuccess(
            emailList: listEmailsOfInbox,
            currentMailboxId: MailboxFixtures.inboxMailbox.id
          )))
        );

        await tester.pump();

        final emptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(emptyEmailWidgetFinder, findsOneWidget);

        final listViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(listViewEmailWidgetFinder, findsNothing);

        // Switch to mailbox Folder 1
        final listEmailsOfFolder1 = [
          EmailFixtures.email1.toPresentationEmail(),
          EmailFixtures.email2.toPresentationEmail(),
        ];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.folder1.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfFolder1);

        await tester.pump();

        final folder1EmptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(folder1EmptyEmailWidgetFinder, findsNothing);

        final folder1ListViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(folder1ListViewEmailWidgetFinder, findsOneWidget);

        final emailTile1Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email1.toPresentationEmail().id?.asString}'),);
        expect(emailTile1Finder, findsOneWidget);

        final emailTile2Finder = find.byKey(Key('email_tile_builder_${EmailFixtures.email2.toPresentationEmail().id?.asString}'),);
        expect(emailTile2Finder, findsOneWidget);

        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });

      testWidgets(
        'WHEN switch from old mailbox to new mailbox\n'
        'AND old mailbox has email, new mailbox has no email\n'
        'ThreadView SHOULD display empty view',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        final widget = makeTestableWidget(child: MailboxDashBoardView());
        await tester.pumpWidget(widget);

        // Open mailbox Inbox
        final listEmailsOfInbox = <PresentationEmail>[
          EmailFixtures.email1.toPresentationEmail(),
          EmailFixtures.email2.toPresentationEmail(),
        ];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.inboxMailbox.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfInbox);

        threadController.consumeState(
          Stream.value(Right(GetAllEmailSuccess(
            emailList: listEmailsOfInbox,
            currentMailboxId: MailboxFixtures.inboxMailbox.id
          )))
        );

        await tester.pump();

        final emptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(emptyEmailWidgetFinder, findsNothing);

        // Switch to mailbox Folder 1
        final listEmailsOfFolder1 = <PresentationEmail>[];
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.folder1.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfFolder1);

        threadController.consumeState(
          Stream.value(Right(GetAllEmailSuccess(
            emailList: listEmailsOfFolder1,
            currentMailboxId: MailboxFixtures.folder1.id
          )))
        );

        await tester.pump();

        final folder1EmptyEmailWidgetFinder = find.byKey(const Key(UiKeys.emptyThreadView));
        expect(folder1EmptyEmailWidgetFinder, findsOneWidget);

        final folder1ListViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(folder1ListViewEmailWidgetFinder, findsNothing);

        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });

      testWidgets(
        'LoadMoreButton SHOULD be displayed\n'
        'WHEN the load more action returns a full page',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        final widget = makeTestableWidget(child: MailboxDashBoardView());
        await tester.pumpWidget(widget);

        // Open mailbox Inbox
        final listEmailsOfInbox = List.generate(
          3,
          (index) => PresentationEmail(
            id: EmailId(Id('id_$index')),
            mailboxIds: {
              MailboxFixtures.inboxMailbox.id!: true
            }
          ));
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.inboxMailbox.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfInbox);

        // A full page response signals more emails may exist on the server
        final emailList = List.generate(
          ThreadConstants.maxCountEmails,
          (index) => PresentationEmail(
            id: EmailId(Id('load_more_$index')),
            mailboxIds: {
              MailboxFixtures.inboxMailbox.id!: true
            }
          ),
        );
        threadController.consumeState(Stream.value(Right(LoadMoreEmailsSuccess(
          emailList,
          serverEmailCount: emailList.length,
        ))));

        await tester.pump();

        final listViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(listViewEmailWidgetFinder, findsOneWidget);

        expect(find.text('Load more'), findsOneWidget);

        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });

      testWidgets(
        'LoadMoreButton SHOULD not be displayed\n'
        'WHEN the load more action returns a empty list',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final dpi = tester.view.devicePixelRatio;
        tester.view.physicalSize = Size(dpi * 1920 * 2, dpi * 1080 * 2);

        when(mailboxDashboardController.spamReportController.spamReportState).thenReturn(Rx(SpamReportState.disabled));
        when(mailboxDashboardController.spamReportController.presentationSpamMailbox).thenReturn(Rxn(null));
        when(mailboxDashboardController.downloadController.listDownloadTaskState).thenReturn(RxList([]));
        when(mailboxDashboardController.labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
        when(mailboxDashboardController.labelController.labels).thenReturn(RxList([]));
        when(composerManager.composers).thenReturn(RxMap({}));

        final widget = makeTestableWidget(child: MailboxDashBoardView());
        await tester.pumpWidget(widget);

        // Open mailbox Inbox
        final listEmailsOfInbox = List.generate(
          3,
          (index) => PresentationEmail(
            id: EmailId(Id('id_$index')),
            mailboxIds: {
              MailboxFixtures.inboxMailbox.id!: true
            }
          ));
        mailboxDashboardController.setSelectedMailbox(MailboxFixtures.inboxMailbox.toPresentationMailbox());
        mailboxDashboardController.updateEmailList(listEmailsOfInbox);

        // Perform load more action
        final emailList = <PresentationEmail>[];
        threadController.consumeState(Stream.value(Right(LoadMoreEmailsSuccess(
          emailList,
          serverEmailCount: emailList.length,
        ))));

        await tester.pump();

        final listViewEmailWidgetFinder = find.byKey(const PageStorageKey('list_presentation_email_in_threads'));
        expect(listViewEmailWidgetFinder, findsOneWidget);

        expect(find.text('Load more'), findsNothing);

        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });
    });

    group('MailboxView', () {
      testWidgets(
        'GIVEN AI Needs Action is enabled and session supports AI '
        'WHEN mailboxes are loaded '
        'THEN Action Required folder is displayed',
        (tester) async {
          final currentMailboxList = <PresentationMailbox>[
            MailboxFixtures.inboxMailbox.toPresentationMailbox(),
            MailboxFixtures.sentMailbox.toPresentationMailbox(),
            MailboxFixtures.folder1.toPresentationMailbox(),
            MailboxFixtures.mailboxA.toPresentationMailbox(),
            MailboxFixtures.mailboxB.toPresentationMailbox(),
            MailboxFixtures.mailboxC.toPresentationMailbox(),
            MailboxFixtures.mailboxD.toPresentationMailbox(),
          ];

          final defaultTree = MailboxTree(
            MailboxNode(
              MailboxNode.rootItem(),
              childrenItems: [
                MailboxNode(
                    MailboxFixtures.inboxMailbox.toPresentationMailbox()),
                MailboxNode(
                    MailboxFixtures.sentMailbox.toPresentationMailbox()),
              ],
            ),
          );

          final personalTree = MailboxTree(
            MailboxNode(
              MailboxNode.rootItem(),
              childrenItems: [
                MailboxNode(MailboxFixtures.folder1.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxA.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxB.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxC.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxD.toPresentationMailbox()),
              ],
            ),
          );

          final teamTree = MailboxTree(MailboxNode.root());
          final currentSession = SessionFixtures.aliceSessionWithAICapability;

          // Arrange
          arrangeSidebarMenu();

          when(
            treeBuilder.generateMailboxTreeInUI(
              allMailboxes: anyNamed('allMailboxes'),
              currentCollection: anyNamed('currentCollection'),
              mailboxIdSelected: anyNamed('mailboxIdSelected'),
              mailboxIdExpanded: anyNamed('mailboxIdExpanded'),
            ),
          ).thenAnswer(
            (_) async => MailboxCollection(
              allMailboxes: currentMailboxList,
              defaultTree: defaultTree,
              personalTree: personalTree,
              teamMailboxTree: teamTree,
            ),
          );

          mailboxDashboardController.isAINeedsActionSettingEnabled.value = true;
          mailboxDashboardController.sessionCurrent = currentSession;

          // Act
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(
              child: MailboxView(),
            ),
            logicalSize: const Size(1920, 1080),
            platform: TargetPlatform.macOS,
          );

          mailboxController.consumeState(
            Stream.value(
              Right(
                GetAllMailboxSuccess(
                  mailboxList: currentMailboxList,
                  currentMailboxState: MailboxFixtures.currentState,
                ),
              ),
            ),
          );

          await tester.pump();
          mailboxController.defaultMailboxTree.refresh();
          await tester.pump();

          // Assert
          verify(
            treeBuilder.generateMailboxTreeInUI(
              allMailboxes: anyNamed('allMailboxes'),
              currentCollection: anyNamed('currentCollection'),
              mailboxIdSelected: anyNamed('mailboxIdSelected'),
              mailboxIdExpanded: anyNamed('mailboxIdExpanded'),
            ),
          ).called(1);

          verify(
            createDefaultMailboxInteractor.execute(any, any, any),
          ).called(1);

          expect(find.byType(MailboxView), findsOneWidget);
          expect(find.byType(SidebarMailboxItem), findsAtLeastNWidgets(1));

          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is SidebarMailboxItem &&
                  widget.mailboxNode.item.id ==
                      PresentationMailbox.actionRequiredFolder.id,
            ),
            findsOneWidget,
          );

          expect(
            find.text(AppLocalizations().actionRequiredMailboxDisplayName),
            findsOneWidget,
          );

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN AI Needs Action is disabled or session not supports AI '
        'WHEN mailboxes are loaded '
        'THEN Action Required folder is not displayed',
        (tester) async {
          final currentMailboxList = <PresentationMailbox>[
            MailboxFixtures.inboxMailbox.toPresentationMailbox(),
            MailboxFixtures.sentMailbox.toPresentationMailbox(),
            MailboxFixtures.folder1.toPresentationMailbox(),
            MailboxFixtures.mailboxA.toPresentationMailbox(),
            MailboxFixtures.mailboxB.toPresentationMailbox(),
            MailboxFixtures.mailboxC.toPresentationMailbox(),
            MailboxFixtures.mailboxD.toPresentationMailbox(),
          ];

          final defaultTree = MailboxTree(
            MailboxNode(
              MailboxNode.rootItem(),
              childrenItems: [
                MailboxNode(
                    MailboxFixtures.inboxMailbox.toPresentationMailbox()),
                MailboxNode(
                    MailboxFixtures.sentMailbox.toPresentationMailbox()),
              ],
            ),
          );

          final personalTree = MailboxTree(
            MailboxNode(
              MailboxNode.rootItem(),
              childrenItems: [
                MailboxNode(MailboxFixtures.folder1.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxA.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxB.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxC.toPresentationMailbox()),
                MailboxNode(MailboxFixtures.mailboxD.toPresentationMailbox()),
              ],
            ),
          );

          final teamTree = MailboxTree(MailboxNode.root());
          final currentSession =
              SessionFixtures.aliceSessionWithoutAICapability;

          // Arrange
          arrangeSidebarMenu();

          when(
            treeBuilder.generateMailboxTreeInUI(
              allMailboxes: anyNamed('allMailboxes'),
              currentCollection: anyNamed('currentCollection'),
              mailboxIdSelected: anyNamed('mailboxIdSelected'),
              mailboxIdExpanded: anyNamed('mailboxIdExpanded'),
            ),
          ).thenAnswer(
            (_) async => MailboxCollection(
              allMailboxes: currentMailboxList,
              defaultTree: defaultTree,
              personalTree: personalTree,
              teamMailboxTree: teamTree,
            ),
          );

          mailboxDashboardController.isAINeedsActionSettingEnabled.value =
              false;
          mailboxDashboardController.sessionCurrent = currentSession;

          // Act
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(
              child: MailboxView(),
            ),
            logicalSize: const Size(1920, 1080),
            platform: TargetPlatform.macOS,
          );

          mailboxController.consumeState(
            Stream.value(
              Right(
                GetAllMailboxSuccess(
                  mailboxList: currentMailboxList,
                  currentMailboxState: MailboxFixtures.currentState,
                ),
              ),
            ),
          );

          await tester.pump();
          mailboxController.defaultMailboxTree.refresh();
          await tester.pump();

          // Assert
          verify(
            treeBuilder.generateMailboxTreeInUI(
              allMailboxes: anyNamed('allMailboxes'),
              currentCollection: anyNamed('currentCollection'),
              mailboxIdSelected: anyNamed('mailboxIdSelected'),
              mailboxIdExpanded: anyNamed('mailboxIdExpanded'),
            ),
          ).called(1);

          verify(
            createDefaultMailboxInteractor.execute(any, any, any),
          ).called(1);

          expect(find.byType(MailboxView), findsOneWidget);
          expect(find.byType(SidebarMailboxItem), findsAtLeastNWidgets(1));

          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is SidebarMailboxItem &&
                  widget.mailboxNode.item.id ==
                      PresentationMailbox.actionRequiredFolder.id,
            ),
            findsNothing,
          );

          expect(
            find.text(AppLocalizations().actionRequiredMailboxDisplayName),
            findsNothing,
          );

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN the sidebar is wrapped in a scroll behavior '
        'WHEN the sidebar list is built '
        'THEN it uses the bouncing physics of that behavior',
        (tester) async {
          // Arrange
          arrangeSidebarMenu();

          // Act: Android defaults to clamping physics, so bouncing can only
          // come from the scroll behavior the view installs around the sidebar.
          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(
              child: MailboxView(),
            ),
            logicalSize: const Size(1920, 1080),
            platform: TargetPlatform.android,
          );

          // Assert
          final scrollable = tester.widget<Scrollable>(
            _verticalScrollableIn(find.byType(MailboxView)),
          );
          expect(scrollable.physics, isA<AlwaysScrollableScrollPhysics>());
          expect(scrollable.physics?.parent, isA<BouncingScrollPhysics>());

          WidgetFixtures.resetResponsive(tester);
        },
      );

      for (final isWebDesktop in [true, false]) {
        final layout = isWebDesktop ? 'web desktop' : 'drawer';
        final style = isWebDesktop
            ? LinagoraSidebarStyle.light()
            : LinagoraSidebarStyle.light().copyWith(
                section: LinagoraSidebarSectionStyleOverride.drawer,
              );

        testWidgets(
          'GIVEN the $layout sidebar with labels available '
          'WHEN the section headers are built '
          'THEN their actions use the $layout symbols, gap and tap target',
          (tester) async {
            // Arrange
            arrangeSidebarMenu();
            when(responsiveUtils.isWebDesktop(any)).thenReturn(isWebDesktop);
            addTearDown(() => when(responsiveUtils.isWebDesktop(any)).thenReturn(false));
            mailboxDashboardController.sessionCurrent = createPremiumSession();
            mailboxDashboardController.accountId.value =
                AccountFixtures.aliceAccountId;
            when(labelController.isLabelSettingEnabled)
                .thenReturn(RxBool(true));
            when(labelController.isLabelCapabilitySupported(any, any))
                .thenReturn(true);
            when(labelController.labelListExpandMode)
                .thenReturn(Rx(ExpandMode.EXPAND));
            when(labelController.labelAppBarKey).thenReturn(GlobalKey());

            // Act
            addTearDown(() => WidgetFixtures.resetResponsive(tester));
            await WidgetFixtures.pumpResponsiveWidget(
              tester,
              WidgetFixtures.makeTestableWidget(child: MailboxView()),
              logicalSize: const Size(1920, 1080),
            );

            // Assert
            Finder within(String key, Type type) => find.descendant(
                  of: find.byKey(Key(key)),
                  matching: find.byType(type),
                );
            final search = tester.getRect(
              within(UiKeys.mailboxSearchButton, SvgPicture),
            );
            final add = tester.getRect(
              within(UiKeys.addNewFolderButton, SvgPicture),
            );
            void expectSquare(Size size, double side) {
              expect(size.width, closeTo(side, 0.01));
              expect(size.height, closeTo(side, 0.01));
            }

            expectSquare(search.size, style.sectionHeaderActionIconSize);
            expectSquare(add.size, style.sectionHeaderActionIconSize);
            expect(
              add.left - search.right,
              closeTo(style.sectionHeaderActionSpacing, 0.01),
            );
            for (final key in [
              UiKeys.mailboxSearchButton,
              UiKeys.addNewFolderButton,
              UiKeys.addNewLabelButton,
            ]) {
              expectSquare(
                tester.getSize(within(key, InkResponse)),
                style.sectionHeaderActionTargetSize,
              );
            }
            expect(
              tester
                  .widgetList<SvgPicture>(find.byType(SvgPicture))
                  .map((svg) => svg.bytesLoader)
                  .whereType<SvgAssetLoader>()
                  .where(
                    (loader) =>
                        loader.packageName == LinagoraDesignImages.packageName,
                  )
                  .map((loader) => loader.assetName),
              [
                LinagoraDesignImages.sidebarSearchIcon,
                LinagoraDesignImages.sidebarAddIcon,
                LinagoraDesignImages.sidebarAddIcon,
              ],
            );
          },
        );
      }

      testWidgets(
        'GIVEN personal folders are collapsed '
        'WHEN the sidebar expand controls are pressed '
        'THEN the visible tree follows the folder and category state',
        (tester) async {
          arrangeSidebarMenu();

          final childMailbox = MailboxNode(
            PresentationMailbox(
              MailboxId(Id('personal-child')),
              name: MailboxName('Personal child'),
              parentId: MailboxId(Id('personal-parent')),
            ),
          );
          final parentMailbox = MailboxNode(
            PresentationMailbox(
              MailboxId(Id('personal-parent')),
              name: MailboxName('Personal parent'),
            ),
            childrenItems: [childMailbox],
            expandMode: ExpandMode.COLLAPSE,
          );
          final personalRoot = MailboxNode.root()
            ..addChildNode(parentMailbox);
          mailboxController.updateMailboxTree(
            mailboxCollection: MailboxCollection(
              allMailboxes: [parentMailbox.item, childMailbox.item],
              defaultTree: MailboxTree(MailboxNode.root()),
              personalTree: MailboxTree(personalRoot),
              teamMailboxTree: MailboxTree(MailboxNode.root()),
            ),
          );
          mailboxController.toggleMailboxCategories(MailboxCategories.personalFolders);

          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(child: MailboxView()),
            logicalSize: const Size(1920, 1080),
            platform: TargetPlatform.macOS,
          );

          Finder mailboxById(String id) => find.byWidgetPredicate(
            (widget) =>
                widget is SidebarMailboxItem && widget.mailboxNode.item.id == MailboxId(Id(id)),
          );
          final context = tester.element(find.byType(MailboxView));
          final personalCategory = find.byWidgetPredicate(
            (widget) =>
                widget is LinagoraSidebarItem &&
                widget.label == MailboxCategories.personalFolders.getTitle(context),
          );

          expect(find.byType(LinagoraSidebarMenu), findsOneWidget);
          expect(find.byType(LinagoraSidebarFooter), findsOneWidget);
          expect(mailboxById('personal-parent'), findsNothing);
          expect(mailboxById('personal-child'), findsNothing);

          await tester.tap(personalCategory);
          await tester.pump();

          expect(
            MailboxCategories.personalFolders.getExpandMode(
              mailboxController.mailboxCategoriesExpandMode.value,
            ),
            ExpandMode.EXPAND,
          );
          expect(mailboxById('personal-parent'), findsOneWidget);
          expect(mailboxById('personal-child'), findsNothing);

          await tester.tap(
            find.descendant(
              of: mailboxById('personal-parent'),
              matching: find.byType(LinagoraSidebarControl),
            ),
          );
          await tester.pump();

          expect(mailboxById('personal-child'), findsOneWidget);

          final foldersHeader = find.byWidgetPredicate(
            (widget) =>
                widget is LinagoraSidebarSectionHeader &&
                widget.label == AppLocalizations.of(context).folders,
          );
          await tester.tap(
            find.descendant(
              of: foldersHeader,
              matching: find.byType(LinagoraSidebarControl),
            ),
          );
          await tester.pump();

          expect(mailboxController.foldersExpandMode.value, ExpandMode.COLLAPSE);
          expect(mailboxById('personal-parent'), findsNothing);
          expect(find.byType(LinagoraSidebarFooter), findsOneWidget);

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN the mobile drawer '
        'WHEN the sidebar is built '
        'THEN its footer is pinned outside the always-scrollable body',
        (tester) async {
          arrangeSidebarMenu();

          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(
              child: mobile_mailbox_view.MailboxView(),
            ),
            logicalSize: const Size(375, 720),
            platform: TargetPlatform.android,
          );

          final sidebarScrollable = _verticalScrollableIn(
            find.byType(mobile_mailbox_view.MailboxView),
          );
          final refreshIndicator = tester.widget<RefreshIndicator>(
            find.byType(RefreshIndicator),
          );
          final refreshContext = tester.element(find.byType(RefreshIndicator));

          expect(find.byType(LinagoraSidebarMenu), findsOneWidget);
          expect(find.byType(LinagoraSidebarFooter), findsOneWidget);
          expect(
            find.descendant(
              of: sidebarScrollable,
              matching: find.byType(LinagoraSidebarFooter),
            ),
            findsNothing,
          );
          expect(
            tester.widget<Scrollable>(sidebarScrollable).physics,
            isA<AlwaysScrollableScrollPhysics>(),
          );
          expect(
            refreshIndicator.notificationPredicate(
              _scrollNotification(refreshContext, AxisDirection.down),
            ),
            isTrue,
          );
          expect(
            refreshIndicator.notificationPredicate(
              _scrollNotification(refreshContext, AxisDirection.right),
            ),
            isFalse,
          );

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN premium and storage are available on web '
        'WHEN ecosystem paywall loads and clears after the first render '
        'THEN increase-space CTA follows its availability',
        (tester) async {
          arrangeIncreaseSpaceAvailable();
          await pumpWebMailbox(tester);

          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          cachePaywallUrlTemplate('javascript:alert(1)');
          await tester.pump();

          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          cachePaywallUrlTemplate('https://domain.tld/#/premium');
          await tester.pump();

          expect(find.byType(LinagoraSidebarUpsellButton), findsOneWidget);

          cachePaywallUrlTemplate(null);
          await tester.pump();

          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN premium and storage are available on web '
        'WHEN Workplace FQDN loads and clears after the first render '
        'THEN increase-space CTA follows its availability',
        (tester) async {
          arrangeIncreaseSpaceAvailable();
          final providerContainer = await pumpWebMailbox(tester);

          providerContainer
              .read(workplaceFqdnUserInfoProvider.notifier)
              .setFqdn('workplace.domain.tld');
          await tester.pumpAndSettle();

          expect(find.byType(LinagoraSidebarUpsellButton), findsOneWidget);

          providerContainer
              .read(workplaceFqdnUserInfoProvider.notifier)
              .setFqdn(null);
          await tester.pump();

          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN increase-space CTA is visible '
        'WHEN paywall becomes unavailable before the button rebuilds '
        'THEN the stale tap does not navigate',
        (tester) async {
          arrangeIncreaseSpaceAvailable();
          final paywallLauncher = RecordingPaywallLauncher();
          testPaywallLauncher = paywallLauncher;
          cachePaywallUrlTemplate('https://domain.tld/premium');
          await pumpWebMailbox(tester);

          expect(find.byType(LinagoraSidebarUpsellButton), findsOneWidget);

          cachePaywallUrlTemplate(null);
          await tester.tap(find.byType(LinagoraSidebarUpsellButton));

          expect(paywallLauncher.launchCount, 0);

          await tester.pump();
          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN all increase-space conditions are available '
        'WHEN the mobile drawer is built '
        'THEN increase-space CTA remains hidden',
        (tester) async {
          arrangeIncreaseSpaceAvailable();
          cachePaywallUrlTemplate('https://domain.tld/paywall');

          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(
              child: mobile_mailbox_view.MailboxView(),
            ),
            logicalSize: const Size(375, 720),
            platform: TargetPlatform.android,
          );

          expect(find.byType(LinagoraSidebarUpsellButton), findsNothing);

          WidgetFixtures.resetResponsive(tester);
        },
      );

      testWidgets(
        'GIVEN storage quotas cross display thresholds '
        'WHEN the sidebar footer rebuilds '
        'THEN it maps normal, warning and full states correctly',
        (tester) async {
          arrangeSidebarMenu();

          mailboxDashboardController.octetsQuota.value = _storageQuota(
            used: 80,
            hardLimit: 100,
            warnLimit: 90,
          );

          addTearDown(() => WidgetFixtures.resetResponsive(tester));
          await WidgetFixtures.pumpResponsiveWidget(
            tester,
            WidgetFixtures.makeTestableWidget(child: MailboxView()),
            logicalSize: const Size(1920, 1080),
            platform: TargetPlatform.macOS,
          );

          expect(find.byType(LinagoraSidebarStorage), findsNothing);

          mailboxDashboardController.octetsQuota.value = _storageQuota(
            used: 81,
            hardLimit: 100,
            warnLimit: 90,
          );
          await tester.pump();

          var storage = tester.widget<LinagoraSidebarStorage>(
            find.byType(LinagoraSidebarStorage),
          );
          expect(storage.progress, 0.81);
          expect(
            storage.progressState,
            LinagoraSidebarStorageProgressState.normal,
          );
          expect(
            storage.statusState,
            LinagoraSidebarStorageStatusState.normal,
          );

          mailboxDashboardController.octetsQuota.value = _storageQuota(
            used: 90,
            hardLimit: 100,
            warnLimit: 90,
          );
          await tester.pump();

          storage = tester.widget<LinagoraSidebarStorage>(
            find.byType(LinagoraSidebarStorage),
          );
          expect(
            storage.progressState,
            LinagoraSidebarStorageProgressState.warning,
          );
          expect(
            storage.statusState,
            LinagoraSidebarStorageStatusState.normal,
          );

          mailboxDashboardController.octetsQuota.value = _storageQuota(
            used: 100,
            hardLimit: 100,
            warnLimit: 90,
          );
          await tester.pump();

          storage = tester.widget<LinagoraSidebarStorage>(
            find.byType(LinagoraSidebarStorage),
          );
          expect(
            storage.progressState,
            LinagoraSidebarStorageProgressState.full,
          );
          expect(
            storage.statusState,
            LinagoraSidebarStorageStatusState.error,
          );

          WidgetFixtures.resetResponsive(tester);
        },
      );
    });

    tearDown(Get.deleteAll);
  });
}

Finder _verticalScrollableIn(Finder parent) => find.descendant(
  of: parent,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
).first;

ScrollUpdateNotification _scrollNotification(
  BuildContext context,
  AxisDirection axisDirection,
) => ScrollUpdateNotification(
  context: context,
  depth: 1,
  metrics: FixedScrollMetrics(
    axisDirection: axisDirection,
    devicePixelRatio: 1,
    maxScrollExtent: 48,
    minScrollExtent: 0,
    pixels: 0,
    viewportDimension: 240,
  ),
);

Quota _storageQuota({
  required int used,
  required int hardLimit,
  required int warnLimit,
}) => Quota(
  Id('storage'),
  ResourceType.octets,
  Scope.account,
  'Storage',
  used: UnsignedInt(used),
  hardLimit: UnsignedInt(hardLimit),
  warnLimit: UnsignedInt(warnLimit),
);
