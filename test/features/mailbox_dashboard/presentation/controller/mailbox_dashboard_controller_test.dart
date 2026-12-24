import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/foundation.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:model/notification/notification_payload.dart';
import 'package:tmail_ui_user/main/utils/ios_notification_manager.dart';
import 'package:model/account/authentication_type.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:tmail_ui_user/main/deep_links/deep_link_callback_action_define.dart';
import 'package:tmail_ui_user/main/deep_links/deep_link_data.dart';
import 'package:tmail_ui_user/main/deep_links/deep_links_manager.dart';
import 'package:tmail_ui_user/main/deep_links/open_app_deep_link_data.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/download/domain/usecase/download_attachment_for_web_interactor.dart';
import 'package:tmail_ui_user/features/download/domain/usecase/parse_email_by_blob_id_interactor.dart';
import 'dart:io';

import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/sentry/sentry_manager.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/account_switch_view_factory_provider.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart' show appToastProvider;
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:labels/model/label.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:core/utils/platform_info.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/presentation_email.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:rxdart/subjects.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/base/extensions/handle_mailbox_action_type_extension.dart';
import 'package:tmail_ui_user/features/base/model/filter_filter.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/forbidden_to_send_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/invalid_recipients_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/exceptions/set_method_exception.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/send_email_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/composer/domain/state/save_email_as_drafts_state.dart';
import 'package:tmail_ui_user/features/composer/domain/state/send_email_state.dart';
import 'package:tmail_ui_user/features/composer/domain/state/update_email_drafts_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/domain_activation_pending_dialog.dart';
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
import 'package:tmail_ui_user/features/mailbox/domain/exceptions/empty_folder_name_exception.dart';
import 'package:tmail_ui_user/features/mailbox/domain/exceptions/invalid_mail_format_exception.dart';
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
import 'package:tmail_ui_user/features/mailbox/presentation/action/mailbox_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_controller.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree_builder.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/presentation_label_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/usecases/verify_name_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_recent_search_latest_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/state/get_all_composer_cache_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_stored_email_sort_order_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/quick_search_email_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_composer_cache_by_id_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/remove_email_drafts_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/save_recent_search_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/store_email_sort_order_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/advanced_filter_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/app_grid_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/spam_report_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/email_receive_time_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/email_sort_order_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/search_email_filter.dart';
import 'package:tmail_ui_user/features/search/email/domain/notifier/search_filter_notifier.dart';
import 'package:tmail_ui_user/features/search/email/presentation/notifier/search_email_presentation_notifier.dart';
import 'package:tmail_ui_user/features/server_settings/domain/state/get_server_setting_state.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart'
    if (dart.library.html) 'package:tmail_ui_user/features/network_connection/presentation/web_network_connection_controller.dart';
import 'package:tmail_ui_user/features/paywall/presentation/paywall_launcher.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/delete_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/get_all_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/store_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/usecases/update_sending_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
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
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_store_email_sort_order_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/reopen_composer_cache_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_email_filter_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/main/utils/email_receive_manager.dart';
import 'package:tmail_ui_user/main/utils/ios_sharing_manager.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import 'mailbox_dashboard_controller_test.mocks.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/account_switch_fakes.dart';
import '../../../../fixtures/recording_app_toast.dart';
import '../../../../fixtures/active_account_source_fixtures.dart';
import 'mailbox_dashboard_controller_test_harness.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

@GenerateNiceMocks([
  // write mock specs for unavailable dependencies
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
  MockSpec<IOSSharingManager>(),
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
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<DownloadAttachmentForWebInteractor>(),
  MockSpec<ParseEmailByBlobIdInteractor>(),
  MockSpec<CachingManager>(),
  MockSpec<LanguageCacheManager>(),
  MockSpec<RemoveAllComposerCacheInteractor>(),
  MockSpec<RemoveComposerCacheByIdInteractor>(),
  MockSpec<ToastManager>(),
  MockSpec<TwakeAppManager>(),
  MockSpec<GetAllIdentitiesInteractor>(),
  MockSpec<GetAutoCompleteInteractor>(),
  MockSpec<GetIdentityCacheOnWebInteractor>(),
  MockSpec<ComposerManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<CleanAndGetEmailsInMailboxInteractor>(),
  MockSpec<ClearMailboxInteractor>(),
  MockSpec<GetAuthenticationInfoInteractor>(),
  MockSpec<GetStoredOidcConfigurationInteractor>(),
  MockSpec<GetTokenOIDCInteractor>(),
])
void main() {
  setUpMailboxDashboardControllerTest();

  group('PaywallLauncher navigation', () {
    const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    late List<String> launchedUrls;
    late List<String> receivedMethods;
    late PaywallLauncher paywallLauncher;

    setUp(() {
      launchedUrls = [];
      receivedMethods = [];
      paywallLauncher = const PaywallLauncher();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncherChannel, (call) async {
        receivedMethods.add(call.method);
        if (call.method == 'launch' || call.method == 'launchUrl') {
          final arguments = call.arguments as Map<dynamic, dynamic>;
          launchedUrls.add(arguments['url'] as String);
        }
        return true;
      });
    });

    tearDown(() {
      PlatformInfo.isTestingForWeb = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncherChannel, null);
    });

    testWidgets('should launch a resolved paywall destination',
        (tester) async {
      paywallLauncher.launch(Uri.parse('https://domain.tld/#/premium'));
      await tester.pump();

      expect(launchedUrls, ['https://domain.tld/#/premium']);
    });

    testWidgets('should reject an unsafe resolved destination',
        (tester) async {
      paywallLauncher.launch(Uri.parse('javascript:alert(1)'));
      await tester.pump();

      expect(launchedUrls, isEmpty);
      // Rejected before any platform call, not by a failing launch.
      expect(receivedMethods, isEmpty);
    });
  });

  group('draft saved toast icon:', () {
    testWidgets('uses the legacy action icon after creating a draft',
        (tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);

      mailboxDashboardController.handleSuccessViewState(
        SaveEmailAsDraftsSuccess(EmailId(Id('draft-email')), null),
      );

      verify(
        appToast.showToastMessage(
          any,
          any,
          actionName: anyNamed('actionName'),
          onActionClick: anyNamed('onActionClick'),
          actionIcon: anyNamed('actionIcon'),
          leadingSVGIcon: imagePaths.icMailboxDraftsAction,
          leadingSVGIconColor: anyNamed('leadingSVGIconColor'),
          backgroundColor: anyNamed('backgroundColor'),
          textColor: anyNamed('textColor'),
        ),
      ).called(1);
    });

    testWidgets('uses the legacy action icon after updating a draft',
        (tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);

      mailboxDashboardController.handleSuccessViewState(
        UpdateEmailDraftsSuccess(
          emailId: EmailId(Id('draft-email')),
          attachments: [],
        ),
      );

      verify(
        appToast.showToastMessage(
          any,
          any,
          leadingSVGIcon: imagePaths.icMailboxDraftsAction,
          leadingSVGIconColor: anyNamed('leadingSVGIconColor'),
          backgroundColor: anyNamed('backgroundColor'),
          textColor: anyNamed('textColor'),
        ),
      ).called(1);
    });
  });

  group('send email failure toast:', () {
    setUp(() {
      mailboxDashboardController.sessionCurrent = testSession;
      (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource)
          .show(testAccountId);
    });

    testWidgets('names the rejected addresses on an InvalidRecipientsException',
        (tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);
      when(deleteEmailPermanentlyInteractor.execute(any, any, any, any))
          .thenAnswer((_) => const Stream.empty());

      mailboxDashboardController.handleFailureViewState(
        SendEmailFailure(
          exception: InvalidRecipientsException(
            {},
            {'bad@linagora.com'},
            createdEmailId: EmailId(Id('email-1')),
          ),
        ),
      );

      verify(
        appToast.showToastErrorMessage(
          any,
          argThat(contains('bad@linagora.com')),
          leadingSVGIcon: anyNamed('leadingSVGIcon'),
        ),
      ).called(1);
      verify(deleteEmailPermanentlyInteractor.execute(
        testSession,
        testAccountId,
        EmailId(Id('email-1')),
        null,
      )).called(1);
    });

    testWidgets(
        'shows the domain activation dialog, not a toast, and deletes the refused email '
        'on a ForbiddenToSendException', (tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);
      when(deleteEmailPermanentlyInteractor.execute(any, any, any, any))
          .thenAnswer((_) => const Stream.empty());

      mailboxDashboardController.handleFailureViewState(
        SendEmailFailure(
          exception: ForbiddenToSendException(
            createdEmailId: EmailId(Id('email-1')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DomainActivationPendingDialog), findsOneWidget);
      verifyNever(appToast.showToastErrorMessage(
        any,
        any,
        leadingSVGIcon: anyNamed('leadingSVGIcon'),
      ));
      verify(deleteEmailPermanentlyInteractor.execute(
        testSession,
        testAccountId,
        EmailId(Id('email-1')),
        null,
      )).called(1);

      await tester.tap(find.byKey(LinagoraDialog.primaryActionKey));
      await tester.pumpAndSettle();
      expect(find.byType(DomainActivationPendingDialog), findsNothing);
    });

    testWidgets(
        'deletes nothing when the pre-send check refused before any email was created',
        (tester) async {
      await pumpLocalizedApp(tester);

      mailboxDashboardController.handleFailureViewState(
        SendEmailFailure(exception: ForbiddenToSendException()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DomainActivationPendingDialog), findsOneWidget);
      verifyNever(deleteEmailPermanentlyInteractor.execute(any, any, any, any));

      await tester.tap(find.byKey(LinagoraDialog.closeButtonKey));
      await tester.pumpAndSettle();
      expect(find.byType(DomainActivationPendingDialog), findsNothing);
    });

    testWidgets(
        'should not show the domain activation dialog on another send failure',
        (tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);

      mailboxDashboardController.handleFailureViewState(
        SendEmailFailure(exception: SetMethodException({})),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DomainActivationPendingDialog), findsNothing);
      verify(appToast.showToastErrorMessage(
        any,
        any,
        leadingSVGIcon: anyNamed('leadingSVGIcon'),
      )).called(1);
      verifyNever(deleteEmailPermanentlyInteractor.execute(any, any, any, any));
    });
  });

  testWidgets('applies explicit Sentry opt-in and opt-out from server settings', (tester) async {
    await pumpLocalizedApp(tester);
    await tester.pumpAndSettle();
    final sentryManager = SentryManager.instance
      ..setSentryReportingDefault(false)
      ..setSentryReportingConsent(null);
    addTearDown(() {
      sentryManager
        ..setSentryReportingConsent(null)
        ..setSentryReportingDefault(true);
    });

    mailboxDashboardController.handleSuccessViewState(
      GetServerSettingSuccess(
        TMailServerSettingOptions(sentryUserOptIn: true),
      ),
    );
    expect(sentryManager.isSentryReportingAllowed, isTrue);
    await tester.pumpAndSettle();

    mailboxDashboardController.handleSuccessViewState(
      GetServerSettingSuccess(
        TMailServerSettingOptions(sentryUserOptIn: false),
      ),
    );
    expect(sentryManager.isSentryReportingAllowed, isFalse);
    await tester.pumpAndSettle();
  });

  // Kept before the groups that Get.put controllers without pumping a frame:
  // a testWidgets pump runs every onReady they queued.
  group('handleReceivingFileSharing unreadable files toast:', () {
    late Directory tempShareDir;

    setUp(() {
      PlatformInfo.isTestingForWeb = true;
      tempShareDir = Directory.systemTemp.createTempSync('shared_media_test');
      // onReady, queued by Get.put, reads dotenv on the first frame.
      dotenv.testLoad(mergeWith: {'APP_GRID_AVAILABLE': 'unsupported'});
      when(emailReceiveManager.pendingSharedFileInfo)
          .thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction)
          .thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
      when(mockTwakeAppManager.hasComposer).thenReturn(false);

      Get.put(mailboxDashboardController);

      clearInteractions(composerManager);
      clearInteractions(emailReceiveManager);
    });

    tearDown(() {
      PlatformInfo.isTestingForWeb = false;
      Get.deleteAll();
      tempShareDir.deleteSync(recursive: true);
    });

    SharedMediaFile textShare(String path) => SharedMediaFile(
          path: path,
          type: SharedMediaType.text,
          mimeType: 'text/plain',
        );

    SharedMediaFile fileShare(String fileName) {
      final file = File('${tempShareDir.path}/$fileName')
        ..writeAsStringSync('file content');
      return SharedMediaFile(
        path: file.path,
        type: SharedMediaType.file,
        mimeType: 'text/calendar',
      );
    }

    ComposerArguments capturedComposerArguments() =>
        verify(composerManager.addComposer(captureAny)).captured.single
            as ComposerArguments;

    Future<void> pumpShareToastApp(WidgetTester tester) async {
      await pumpLocalizedApp(tester);
      clearInteractions(appToast);
    }

    SharedMediaFile unreadableShare() => SharedMediaFile(
          path: 'content://media/external/file/1',
          type: SharedMediaType.unreadable,
        );

    testWidgets(
      'an unreadable-only share shows one toast and opens no composer, but is '
      'still consumed from the manager',
      (tester) async {
        await pumpShareToastApp(tester);
        clearInteractions(emailReceiveManager);

        mailboxDashboardController
            .handleReceivingFileSharing([unreadableShare()]);

        final message = verify(
          appToast.showToastErrorMessage(any, captureAny),
        ).captured.single;
        expect(message, 'A shared file could not be read and was not added');
        verifyNever(composerManager.addComposer(any));
        verify(emailReceiveManager.clearPendingFileInfo()).called(1);
      },
    );

    testWidgets(
      'an unreadable file next to a readable one shows a toast and still '
      'opens the composer with the readable file',
      (tester) async {
        await pumpShareToastApp(tester);
        final readable = fileShare('event.ics');

        mailboxDashboardController
            .handleReceivingFileSharing([unreadableShare(), readable]);

        verify(appToast.showToastErrorMessage(any, any)).called(1);
        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, readable.path);
      },
    );

    testWidgets(
      'an unreadable file next to shared text shows a toast and still opens '
      'the composer from the text',
      (tester) async {
        await pumpShareToastApp(tester);

        mailboxDashboardController.handleReceivingFileSharing([
          unreadableShare(),
          textShare('hi'),
        ]);

        verify(appToast.showToastErrorMessage(any, any)).called(1);
        final arguments = capturedComposerArguments();
        expect(
          arguments.emailActionType,
          EmailActionType.composeFromContentShared,
        );
        expect(arguments.emailContents, 'hi');
      },
    );

    testWidgets(
      'several unreadable files show a single toast with the pluralized count',
      (tester) async {
        await pumpShareToastApp(tester);
        final readable = fileShare('event.ics');

        mailboxDashboardController.handleReceivingFileSharing([
          unreadableShare(),
          unreadableShare(),
          readable,
        ]);

        final message = verify(
          appToast.showToastErrorMessage(any, captureAny),
        ).captured.single;
        expect(message, '2 shared files could not be read and were not added');
        expect(capturedComposerArguments().listSharedMediaFile?.length, 1);
      },
    );

    testWidgets(
      'an unreadable file between several readable files opens the composer '
      'with only the readable files, in order',
      (tester) async {
        await pumpShareToastApp(tester);
        final calendar = fileShare('event.ics');
        final contact = fileShare('contact.vcf');

        mailboxDashboardController.handleReceivingFileSharing([
          calendar,
          unreadableShare(),
          contact,
        ]);

        verify(appToast.showToastErrorMessage(any, any)).called(1);
        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(
          arguments.listSharedMediaFile?.map((file) => file.path).toList(),
          [calendar.path, contact.path],
        );
      },
    );

    testWidgets(
      'a share with only readable files shows no unreadable toast',
      (tester) async {
        await pumpShareToastApp(tester);

        mailboxDashboardController.handleReceivingFileSharing([
          fileShare('contact.vcf'),
        ]);

        verifyNever(appToast.showToastErrorMessage(any, any));
      },
    );
  });

  group('search/sort/filter feature:', () {
    setUp(() {
      appProviderContainer
          .read(searchFilterProvider.notifier)
          .set(SearchEmailFilter.initial());
      startMailboxAndThreadControllers();
      (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource).show(testAccountId);
    });

    test('WHEN user search email by keyword, '
    'THEN user filter search result, '
    'THEN user tap on mail box, '
    'SHOULD reset all search and filter options, '
    'THEN query get all email with default options',
    () async {
      // arrange
      when(context.owner).thenReturn(BuildOwner(focusManager: FocusManager()));
      when(context.mounted).thenReturn(true);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      final isLabelSettingEnabled = RxBool(false);
      when(labelController.isLabelSettingEnabled).thenReturn(isLabelSettingEnabled);
      
      // expect query in search controller update as expected
      mailboxDashboardController.searchEmailByQueryString(queryString);
      expect(searchController.committedSearchFilter.text, SearchQuery(queryString));
      
      // expect sort in search controller update as expected
      mailboxDashboardController.selectSortOrderQuickSearchFilter(
        EmailSortOrderType.oldest);
      expect(searchController.sortOrderFiltered, EmailSortOrderType.oldest);

      // expect filter in search controller update as expected
      mailboxDashboardController.selectHasAttachmentSearchFilter();
      expect(searchController.committedSearchFilter.hasAttachment, true);
      mailboxDashboardController.selectReceiveTimeQuickSearchFilter(context, EmailReceiveTimeType.last30Days);
      expect(searchController.committedSearchFilter.emailReceiveTimeType, EmailReceiveTimeType.last30Days);

      // expect mailbox dashboard controller calls GetEmailsInMailboxInteractor
      // when [selectedMailbox] is changed and triggered obx listener in thread controller
      mailboxController.openMailbox(context, PresentationMailbox(testMailboxId));
      await untilCalled(getEmailsInMailboxInteractor.execute(
        any, any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      ));
      expect(searchController.sortOrderFiltered, EmailSortOrderType.oldest);
      expect(searchController.committedSearchFilter, SearchEmailFilter.withSortOrder(EmailSortOrderType.oldest));
      verify(getEmailsInMailboxInteractor.execute(
        testSession, testAccountId,
        limit: ThreadConstants.defaultLimit,
        sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
        emailFilter: threadController.getEmailFilterForLoadMailbox(),
        getLatestChanges: false,
        propertiesCreated: ThreadConstants.propertiesDefault,
        propertiesUpdated: ThreadConstants.propertiesUpdatedDefault,
        useCache: true,
        forceEmailQuery: false,
        collapseThreads: false,
      ));
    });

    test(
      'REGRESSION WHEN search is active and the current mailbox is opened again '
      'THEN the mailbox list SHOULD be reloaded after search is disabled',
      () async {
      when(context.owner).thenReturn(BuildOwner(focusManager: FocusManager()));
      when(context.mounted).thenReturn(true);
      final currentMailbox = PresentationMailbox(testMailboxId);
      mailboxDashboardController.selectedMailbox.value = currentMailbox;
      await pumpEventQueue();
      clearInteractions(getEmailsInMailboxInteractor);
      searchController.activateSimpleSearch();

      mailboxController.openMailbox(context, currentMailbox);

      await untilCalled(getEmailsInMailboxInteractor.execute(
        any,
        any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      ));

      verify(getEmailsInMailboxInteractor.execute(
        any,
        any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      )).called(1);
      },
    );

    test('WHEN user use advanced search/sort/filter feature, '
      'THEN user tap on mail box, '
      'SHOULD reset all advanced search and filter options, '
      'THEN query get all email with default options',
    () async {
      final fromEmailAddress = EmailAddress('test from', 'test-from@gmail.com');
      final toEmailAddress = EmailAddress('test to', 'test-to@gmail.com');
      const emailSubject = 'test subject';
      const emailContainsWord = 'test word';
      const emailNotContainsWord = 'test not word';
      // arrange
      when(context.owner).thenReturn(BuildOwner(focusManager: FocusManager()));
      when(context.mounted).thenReturn(true);

      // expect query in advanced filter controller update as expected
      final filterNotifier = appProviderContainer.read(searchFilterProvider.notifier);
      filterNotifier.set(SearchEmailFilter.initial());
      advancedFilterController.updateListEmailAddress(FilterField.from, [fromEmailAddress], filterNotifier);
      advancedFilterController.updateListEmailAddress(FilterField.to, [toEmailAddress], filterNotifier);
      advancedFilterController.onTextChanged(FilterField.subject, emailSubject, filterNotifier);
      advancedFilterController.onTextChanged(FilterField.hasKeyword, emailContainsWord, filterNotifier);
      advancedFilterController.onTextChanged(FilterField.notKeyword, emailNotContainsWord, filterNotifier);
      // mailbox: impossible? due to private field
      advancedFilterController.updateReceiveDateSearchFilter(
        context,
        EmailReceiveTimeType.last30Days,
        committedFilter: appProviderContainer.read(searchFilterProvider),
        filterNotifier: filterNotifier);
      filterNotifier.setSortOrder(EmailSortOrderType.relevance);
      advancedFilterController.applyAdvancedSearchFilter(
        committedFilter: appProviderContainer.read(searchFilterProvider),
        filterNotifier: filterNotifier);
      final filterAfterAdvancedSearch = searchController.committedSearchFilter;
      expect(filterAfterAdvancedSearch.from, equals({fromEmailAddress.email!}));
      expect(filterAfterAdvancedSearch.to, equals({toEmailAddress.email!}));
      expect(filterAfterAdvancedSearch.subject, equals(emailSubject));
      expect(filterAfterAdvancedSearch.sortOrderType, equals(EmailSortOrderType.relevance));
      expect(filterAfterAdvancedSearch.text, equals(SearchQuery(emailContainsWord)));
      expect(filterAfterAdvancedSearch.notKeyword, equals({emailNotContainsWord}));
      expect(filterAfterAdvancedSearch.emailReceiveTimeType, equals(EmailReceiveTimeType.last30Days));
      // Pagination cursors are resolved per search request, not committed to
      // the shared search filter.
      expect(filterAfterAdvancedSearch.startDate, isNotNull);
      expect(filterAfterAdvancedSearch.endDate, isNotNull);
      expect(filterAfterAdvancedSearch.before, isNull);
      expect(filterAfterAdvancedSearch.after, isNull);

      // expect mailbox dashboard controller calls GetEmailsInMailboxInteractor
      // when [selectedMailbox] is changed and triggered obx listener in thread controller
      mailboxController.openMailbox(context, PresentationMailbox(testMailboxId));
      await untilCalled(getEmailsInMailboxInteractor.execute(
        any, any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      ));
      expect(searchController.sortOrderFiltered, SearchEmailFilter.defaultSortOrder);
      expect(searchController.committedSearchFilter, SearchEmailFilter.initial());
      verify(getEmailsInMailboxInteractor.execute(
        testSession, testAccountId,
        limit: ThreadConstants.defaultLimit,
        sort: EmailSortOrderType.mostRecent.getSortOrder().toNullable(),
        emailFilter: threadController.getEmailFilterForLoadMailbox(),
        getLatestChanges: false,
        propertiesCreated: ThreadConstants.propertiesDefault,
        propertiesUpdated: ThreadConstants.propertiesUpdatedDefault,
        useCache: true,
        forceEmailQuery: false,
        collapseThreads: false,
      )).called(1);
    });

    test(
      'WHEN user search email by keyword\n'
      'THEN user select chip filter\n'
      'SHOULD search filter matched with user changed',
    () async {
    // arrange
    when(context.owner).thenReturn(BuildOwner(focusManager: FocusManager()));

    // act
    mailboxDashboardController.searchEmailByQueryString(queryString);
    mailboxDashboardController.selectHasAttachmentSearchFilter();
    mailboxDashboardController.selectReceiveTimeQuickSearchFilter(context, EmailReceiveTimeType.last30Days);

    await untilCalled(searchEmailInteractor.execute(
      any,
      any,
      limit: anyNamed('limit'),
      position: anyNamed('position'),
      sort: anyNamed('sort'),
      filter: anyNamed('filter'),
      collapseThreads: anyNamed('collapseThreads'),
      properties: anyNamed('properties')));

    // assert
    final filterAfterQuickSearch = searchController.committedSearchFilter;
    expect(filterAfterQuickSearch.text, equals(SearchQuery(queryString)));
    expect(filterAfterQuickSearch.emailReceiveTimeType, equals(EmailReceiveTimeType.last30Days));
    expect(filterAfterQuickSearch.hasAttachment, isTrue);
    // Pagination cursors are resolved per search request, not committed to
    // the shared search filter.
    expect(filterAfterQuickSearch.startDate, isNotNull);
    expect(filterAfterQuickSearch.endDate, isNotNull);
    expect(filterAfterQuickSearch.before, isNull);
    expect(filterAfterQuickSearch.after, isNull);
  });

    test(
      'REGRESSION WHEN email search starts from a selected mailbox\n'
      'THEN the mailbox SHOULD remain selected as the Back navigation context',
    () {
      final inbox = PresentationMailbox(
        testMailboxId,
        role: PresentationMailbox.roleInbox,
      );
      mailboxDashboardController.selectedMailbox.value = inbox;

      mailboxDashboardController.searchEmailByQueryString(queryString);

      expect(mailboxDashboardController.selectedMailbox.value, inbox);
    });

    test(
      'REGRESSION WHEN a system Back leaves a search launched from the inbox\n'
      'THEN the inbox list SHOULD be reloaded even though the inbox stays selected',
      () async {
      when(context.owner).thenReturn(BuildOwner(focusManager: FocusManager()));
      when(context.mounted).thenReturn(true);
      // onInit registers the mailboxUIAction listener that handles the action. The harness
      // controller already ran onReady, which a second onInit would schedule again.
      mailboxController = newMailboxController()..onInit();
      // One inbox instance backs both tree and selection, so switching back
      // fires no mailbox change: only the restore can reload, making this a
      // real guard for the fix.
      final inbox = PresentationMailbox(
        testMailboxId,
        role: PresentationMailbox.roleInbox,
      );
      mailboxController.defaultMailboxTree.value = MailboxTree(
        MailboxNode(
          MailboxNode.rootItem(),
          childrenItems: [MailboxNode(inbox)],
        ),
      );
      mailboxDashboardController.selectedMailbox.value = inbox;
      await pumpEventQueue();
      clearInteractions(getEmailsInMailboxInteractor);
      searchController.activateSimpleSearch();

      mailboxDashboardController
          .dispatchMailboxUIAction(SystemBackToInboxAction());

      await untilCalled(getEmailsInMailboxInteractor.execute(
        any,
        any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      ));

      expect(searchController.isSearchEmailRunning, isFalse);
      verify(getEmailsInMailboxInteractor.execute(
        any,
        any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        emailFilter: anyNamed('emailFilter'),
        getLatestChanges: anyNamed('getLatestChanges'),
        propertiesCreated: anyNamed('propertiesCreated'),
        propertiesUpdated: anyNamed('propertiesUpdated'),
        useCache: anyNamed('useCache'),
        forceEmailQuery: anyNamed('forceEmailQuery'),
        collapseThreads: anyNamed('collapseThreads'),
      )).called(1);
    });

    test(
      'WHEN stored sort order is loaded on app restart\n'
      'SHOULD sync sort order to SearchController so inline search bar uses it',
    () {
      mailboxDashboardController.setUpDefaultEmailSortOrder(EmailSortOrderType.oldest);

      expect(searchController.sortOrderFiltered, EmailSortOrderType.oldest);
      expect(searchController.committedSearchFilter.sortOrderType, EmailSortOrderType.oldest);
    });

    test(
      'WHEN setUpDefaultEmailSortOrder is called\n'
      'SHOULD keep currentSortOrder and searchController.sortOrderFiltered in sync',
    () {
      mailboxDashboardController.setUpDefaultEmailSortOrder(EmailSortOrderType.senderAscending);

      expect(
        mailboxDashboardController.currentSortOrder,
        EmailSortOrderType.senderAscending,
      );
      expect(
        searchController.sortOrderFiltered,
        mailboxDashboardController.currentSortOrder,
      );
    });

    test(
      'WHEN setUpDefaultEmailSortOrder is called multiple times\n'
      'SHOULD reflect the last sort order in both currentSortOrder and searchController',
    () {
      mailboxDashboardController.setUpDefaultEmailSortOrder(EmailSortOrderType.oldest);
      mailboxDashboardController.setUpDefaultEmailSortOrder(EmailSortOrderType.senderDescending);

      expect(mailboxDashboardController.currentSortOrder, EmailSortOrderType.senderDescending);
      expect(searchController.sortOrderFiltered, EmailSortOrderType.senderDescending);
    });

    test(
      'WHEN user changes sort order via storeEmailSortOrder\n'
      'SHOULD update currentSortOrder and sync searchController immediately',
    () {
      mailboxDashboardController.storeEmailSortOrder(EmailSortOrderType.subjectAscending);

      expect(
        mailboxDashboardController.currentSortOrder,
        EmailSortOrderType.subjectAscending,
      );
      expect(searchController.sortOrderFiltered, EmailSortOrderType.subjectAscending);
    });

    test(
      'WHEN the dashboard closes\n'
      'SHOULD reset the committed filter and cached result state '
      'via the DashboardSearchCoordinator',
    () {
      appProviderContainer
          .read(searchFilterProvider.notifier)
          .set(SearchEmailFilter(subject: 'invoice'));
      appProviderContainer
          .read(searchEmailPresentationProvider.notifier)
          .setCurrentSearchText('invoice');

      mailboxDashboardController.onClose();

      expect(
        appProviderContainer.read(searchFilterProvider),
        SearchEmailFilter.initial(),
      );
      expect(
        appProviderContainer
            .read(searchEmailPresentationProvider)
            .currentSearchText,
        isEmpty,
      );
    });

    test(
      'WHEN the dashboard closes\n'
      'THEN keeps the Sentry identity until the session is cleared',
      () {
        final sentryManager = SentryManager.instance
          ..setSentryReportingDefault(true)
          ..setSentryReportingConsent(true)
          ..setUser(SentryUser(id: 'active-account'));
        addTearDown(() {
          sentryManager
            ..clearUser()
            ..setSentryReportingConsent(null)
            ..setSentryReportingDefault(true);
        });

        mailboxDashboardController.onClose();

        expect(sentryManager.userForScope?.id, 'active-account');
      },
    );

    tearDown(Get.deleteAll);
  });

  group('spamMailboxId:test', () {
    final junkMailboxId = MailboxId(Id('junk-id'));
    final rolesWithJunk = {
      'should returns Junk mailbox ID if it exists': {
        PresentationMailbox.roleSpam: MailboxId(Id('spam-id')),
        PresentationMailbox.roleJunk: junkMailboxId,
      },
      'should returns junk mailbox ID if spam ID does not exist': {
        PresentationMailbox.roleJunk: junkMailboxId,
      },
    };
    rolesWithJunk.forEach((description, mapDefaultMailboxIdByRole) {
      test(description, () {
        mailboxDashboardController.setMapDefaultMailboxIdByRole(mapDefaultMailboxIdByRole);

        expect(mailboxDashboardController.spamMailboxId, equals(junkMailboxId));
      });
    });

    test('should returns null if neither spam nor junk mailbox ID exists', () {
      // Arrange
      final mapDefaultMailboxIdByRole = <Role, MailboxId>{};
      mailboxDashboardController.setMapDefaultMailboxIdByRole(mapDefaultMailboxIdByRole);
      // Act
      final spamId = mailboxDashboardController.spamMailboxId;

      // Assert
      expect(spamId, isNull);
    });
  });

  group('getSubaddress:test', () {
    setUp(startMailboxAndThreadControllers);

    test('should return subaddress with valid email and folder name', () {
      const String userEmail = 'user@example.com';
      const String folderName = 'folder';
      final result = mailboxController.getSubAddress(userEmail, folderName);

      expect(result, equals('<user+folder@example.com>'));
    });

    test('should throw an error if empty local part', () {
      const userEmail = '@example.com';
      const folderName = 'folder';

      expect(() => mailboxController.getSubAddress(userEmail, folderName), throwsA(isA<InvalidMailFormatException>()));
    });

    test('should throw an error if empty folder name', () {
      const userEmail = 'user@example.com';
      const folderName = '';

      expect(() => mailboxController.getSubAddress(userEmail, folderName), throwsA(isA<EmptyFolderNameException>()));
    });

    test('should throw an error if empty domain', () {
      const userEmail = 'user@';
      const folderName = 'folder';

      expect(() => mailboxController.getSubAddress(userEmail, folderName), throwsA(isA<InvalidMailFormatException>()));
    });

    test('should throw an error if absent `@`', () {
      const userEmail = 'invalid-email-format';
      const folderName = 'folder';

      expect(() => mailboxController.getSubAddress(userEmail, folderName), throwsA(isA<InvalidMailFormatException>()));
    });
  });

  group('selected label removed from the label list:', () {
    final work = Label(id: Id('work'), displayName: 'Work');
    final home = Label(id: Id('home'), displayName: 'Home');
    final workMailbox = PresentationLabelMailbox.initial(work);
    final inbox = PresentationMailbox(
      testMailboxId,
      role: PresentationMailbox.roleInbox,
    );
    late RxList<Label> labels;

    setUp(() {
      when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(true));
      // The list MailboxController listens to once it is ready
      labels = RxList([home, work]);
      when(labelController.labels).thenReturn(labels);

      // Get.put would keep a dashboard left registered by an earlier test,
      // and MailboxController would then read that one
      Get.replace(mailboxDashboardController);
      mailboxDashboardController.onReady();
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
        refreshAllMailboxInteractor);
      // onInit registers the label list listener under test, and schedules onReady itself
      mailboxController.onInit();
      mailboxController.defaultMailboxTree.value = MailboxTree(
        MailboxNode(
          MailboxNode.rootItem(),
          childrenItems: [MailboxNode(inbox)],
        ),
      );
    });

    test('should select the Inbox when the selected label is removed', () {
      mailboxDashboardController.selectedMailbox.value = workMailbox;

      labels.value = [home];

      expect(mailboxDashboardController.selectedMailbox.value, inbox);
    });

    test('should keep the selected label when it is still in the list', () {
      mailboxDashboardController.selectedMailbox.value = workMailbox;

      labels.value = [home, Label(id: Id('work'), displayName: 'Job')];

      expect(mailboxDashboardController.selectedMailbox.value, workMailbox);
    });

    test('should keep the selected label when another label is removed', () {
      mailboxDashboardController.selectedMailbox.value = workMailbox;

      labels.value = [work];

      expect(mailboxDashboardController.selectedMailbox.value, workMailbox);
    });

    test('should keep a folder selected when all labels are removed', () {
      final folder = PresentationMailbox(MailboxId(Id('folder')));
      mailboxDashboardController.selectedMailbox.value = folder;

      labels.value = [];

      expect(mailboxDashboardController.selectedMailbox.value, folder);
    });
  });

  group('handleReceivingFileSharing share routing:', () {
    late Directory tempShareDir;

    setUp(() {
      // Force the web path so openComposer routes through the mocked
      // ComposerManager (the mobile path navigates and can't be observed here).
      PlatformInfo.isTestingForWeb = true;
      tempShareDir = Directory.systemTemp.createTempSync('shared_media_test');
      when(emailReceiveManager.pendingSharedFileInfo)
          .thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction)
          .thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
      when(mockTwakeAppManager.hasComposer).thenReturn(false);

      Get.put(mailboxDashboardController);

      // The mocks are shared across the whole file; drop interactions
      // recorded by earlier tests (and by onInit above) so per-test
      // verify/verifyNever counts start from zero.
      clearInteractions(composerManager);
      clearInteractions(emailReceiveManager);
    });

    tearDown(() {
      PlatformInfo.isTestingForWeb = false;
      tempShareDir.deleteSync(recursive: true);
    });

    SharedMediaFile textShare(String path, String? mimeType) => SharedMediaFile(
          path: path,
          type: SharedMediaType.text,
          mimeType: mimeType,
        );

    // A text-format file (EXTRA_STREAM copied to cache), as EmailReceiveManager
    // hands it on once it confirmed the copy: a file with its text mime type.
    SharedMediaFile textFileShare(String fileName, String? mimeType) {
      final file = File('${tempShareDir.path}/$fileName')
        ..writeAsStringSync('file content');
      return SharedMediaFile(path: file.path, type: SharedMediaType.file, mimeType: mimeType);
    }

    ComposerArguments capturedComposerArguments() =>
        verify(composerManager.addComposer(captureAny)).captured.single
            as ComposerArguments;

    test(
      'a text share naming an existing file opens the composer with that text '
      'in the body and attaches nothing',
      () {
        final existingFile = File('${tempShareDir.path}/data.bin')
          ..writeAsStringSync('app data');

        mailboxDashboardController.handleReceivingFileSharing([
          textShare(existingFile.path, 'text/plain'),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromContentShared);
        expect(arguments.emailContents, existingFile.path);
        expect(arguments.listSharedMediaFile, isNull);
      },
    );

    test(
      'a multi-item share attaches only its files and puts a text item naming '
      'an existing file in the body',
      () {
        final existingFile = File('${tempShareDir.path}/data.bin')
          ..writeAsStringSync('app data');
        final calendar = textFileShare('event.ics', 'text/calendar');

        mailboxDashboardController.handleReceivingFileSharing([
          calendar,
          textShare(existingFile.path, 'text/plain'),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromContentShared);
        expect(arguments.emailContents, existingFile.path);
        expect(arguments.listSharedMediaFile?.map((file) => file.path).toList(), [calendar.path]);
      },
    );

    test(
      'a multi-item share holding only text items puts every text in the body '
      'and attaches nothing',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('first line', 'text/plain'),
          textShare('second line', 'text/plain'),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromContentShared);
        expect(arguments.emailContents, 'first line\nsecond line');
        expect(arguments.listSharedMediaFile, isEmpty);
      },
    );

    test(
      'a multi-item share of files only attaches them without body text',
      () {
        final calendar = textFileShare('event.ics', 'text/calendar');
        final contact = textFileShare('contact.vcf', 'text/vcard');

        mailboxDashboardController.handleReceivingFileSharing([calendar, contact]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.emailContents, isNull);
        expect(
          arguments.listSharedMediaFile?.map((file) => file.path).toList(),
          [calendar.path, contact.path],
        );
      },
    );

    test(
      'a multi-item share of text and a link keeps the link in the body',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('Read this', 'text/plain'),
          SharedMediaFile(path: 'https://example.com/a', type: SharedMediaType.url),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailContents, contains('https://example.com/a'));
      },
    );

    test(
      'a multi-item share of a file and a link attaches the file and keeps '
      'the link in the body',
      () {
        final contact = textFileShare('contact.vcf', 'text/vcard');

        mailboxDashboardController.handleReceivingFileSharing([
          contact,
          SharedMediaFile(path: 'https://example.com/a', type: SharedMediaType.url),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailContents, contains('https://example.com/a'));
        expect(arguments.listSharedMediaFile?.map((file) => file.path).toList(), [contact.path]);
      },
    );

    test('a mailto intent encodes again the folder name that Android decoded', () {
      mailboxDashboardController.handleReceivingFileSharing([
        SharedMediaFile(path: 'bob+My Folder@example.com', type: SharedMediaType.mailto),
      ]);

      expect(
        capturedComposerArguments().listEmailAddress,
        [EmailAddress('bob [My Folder]', 'bob+My%20Folder@example.com')],
      );
    });

    group('while a delegated mailbox is shown', () {
      late RecordingAccountSwitchNotifier switchNotifier;
      late RecordingAppToast recordingAppToast;
      late ProviderContainer container;

      setUp(() {
        switchNotifier = RecordingAccountSwitchNotifier();
        recordingAppToast = RecordingAppToast();
        container = ProviderContainer(overrides: [
          accountSwitchProvider.overrideWith(() => switchNotifier),
          accountSwitchViewFactoryProvider.overrideWithValue((_) => FakeAccountSwitchView()),
          appToastProvider.overrideWithValue(recordingAppToast.toast),
        ]);
        addTearDown(container.dispose);
        container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
        container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);
        (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource).show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
      });

      Future<SharedMediaFile> shareVCard(WidgetTester tester) async {
        await pumpLocalizedApp(tester, container: container);
        final share = textFileShare('contact.vcf', 'text/vcard');
        mailboxDashboardController.handleReceivingFileSharing([share]);
        await tester.pump();
        return share;
      }

      testWidgets('SHOULD switch to mine, then open the composer from a share', (tester) async {
        final share = await shareVCard(tester);

        expect(switchNotifier.switchToCalls, [DelegationFixtures.aliceAccountId]);
        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, share.path);
      });

      testWidgets('SHOULD NOT open the composer from a share when the switch to mine is refused', (tester) async {
        switchNotifier.nextResult = const AccountSwitchRefused(AccountSwitchRefusal.composerOpen);

        await shareVCard(tester);

        expect(switchNotifier.switchToCalls, [DelegationFixtures.aliceAccountId]);
        verifyNever(composerManager.addComposer(any));
        expect(recordingAppToast.errorMessages, [AppLocalizations().closeComposerBeforeSwitchingAccounts]);
      });

      for (final ignoredShare in [
        SharedMediaFile(path: 'twakemail.mobile://openApp?type=openApp', type: SharedMediaType.url),
        SharedMediaFile(path: 'content://unreadable', type: SharedMediaType.unreadable),
        SharedMediaFile(path: 'not-an-address', type: SharedMediaType.mailto),
        SharedMediaFile(path: '  ', type: SharedMediaType.text),
      ]) {
        testWidgets(
          'SHOULD NOT switch to mine for an ignored ${ignoredShare.type.name} event',
          (tester) async {
            await pumpLocalizedApp(tester, container: container);

            mailboxDashboardController.handleReceivingFileSharing([ignoredShare]);
            await tester.pump();

            expect(switchNotifier.switchToCalls, isEmpty);
            verifyNever(composerManager.addComposer(any));
            expect(recordingAppToast.errorMessages, isEmpty);
          },
        );
      }
    });

    test(
      'a vCard file whose mime carries a charset parameter still opens the '
      'composer from the shared file (composeFromFileShared)',
      () {
        final share = textFileShare('contact.vcf', 'text/x-vcard;charset=utf-8');

        mailboxDashboardController.handleReceivingFileSharing([share]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, share.path);
      },
    );

    test(
      'a vCard file with the standard text/vcard mime (not the legacy x-vcard) '
      'opens the composer from the shared file (composeFromFileShared)',
      () {
        final share = textFileShare('contact.vcf', 'text/vcard');

        mailboxDashboardController.handleReceivingFileSharing([share]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, share.path);
      },
    );

    test(
      'a calendar (.ics) file share opens the composer from the shared file, '
      'not with the file path pasted into the body',
      () {
        final share = textFileShare('event.ics', 'text/calendar');

        mailboxDashboardController.handleReceivingFileSharing([share]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, share.path);
      },
    );

    test(
      'a text/plain share with mixed-case charset parameter opens the composer '
      'from body content (composeFromContentShared)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('shared body text', 'Text/Plain; Charset=UTF-8'),
        ]);

        final arguments = capturedComposerArguments();
        expect(
          arguments.emailActionType,
          EmailActionType.composeFromContentShared,
        );
        expect(arguments.emailContents, 'shared body text');
      },
    );

    test(
      'a text/html share opens the composer from body content '
      '(composeFromContentShared)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('<p>hi</p>', 'text/html;charset=utf-8'),
        ]);

        final arguments = capturedComposerArguments();
        expect(
          arguments.emailActionType,
          EmailActionType.composeFromContentShared,
        );
        expect(arguments.emailContents, '<p>hi</p>');
      },
    );

    test(
      'a literal text share without any mime type opens the composer from '
      'body content (composeFromContentShared)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('plain sentence with no mime', null),
        ]);

        final arguments = capturedComposerArguments();
        expect(
          arguments.emailActionType,
          EmailActionType.composeFromContentShared,
        );
        expect(arguments.emailContents, 'plain sentence with no mime');
      },
    );

    test(
      'a handled share is consumed from the manager, so the replaying subject '
      'cannot re-deliver it to a future subscriber',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          textShare('shared body text', 'text/plain'),
        ]);

        verify(emailReceiveManager.clearPendingFileInfo()).called(1);
      },
    );

    test(
      'an empty share event is ignored without touching the manager '
      '(guards against clear-emits-empty recursion)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([]);

        verifyNever(emailReceiveManager.clearPendingFileInfo());
        verifyNever(composerManager.addComposer(any));
      },
    );

    SharedMediaFile urlShare(String path) => SharedMediaFile(
          path: path,
          type: SharedMediaType.url,
        );

    test(
      'a mailto url share opens the composer with recipient and subject '
      'parsed from the mailto link (composeFromMailtoUri)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          urlShare('mailto:user@example.com?subject=Hello'),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromMailtoUri);
        expect(arguments.listEmailAddress?.first.email, 'user@example.com');
        expect(arguments.subject, 'Hello');
      },
    );

    test(
      'a mailto url share keeps the cc and bcc recipients of the mailto link',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          urlShare(
            'mailto:user@example.com?cc=cc@example.com&bcc=bcc@example.com',
          ),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.cc?.single.email, 'cc@example.com');
        expect(arguments.bcc?.single.email, 'bcc@example.com');
      },
    );

    test(
      'a non-mailto url share opens nothing on non-iOS platforms — Android '
      'url-type events are deep-link VIEW intents owned by DeepLinksManager',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          urlShare('twakemail.mobile://openApp?registrationUrl=example.com'),
        ]);

        verifyNever(composerManager.addComposer(any));
      },
    );

    test(
      'a file share opens the composer from the shared file '
      '(composeFromFileShared)',
      () {
        final share = SharedMediaFile(
          path: '${tempShareDir.path}/report.pdf',
          type: SharedMediaType.file,
          mimeType: 'application/pdf',
        );

        mailboxDashboardController.handleReceivingFileSharing([share]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromFileShared);
        expect(arguments.listSharedMediaFile?.single.path, share.path);
      },
    );

    test(
      'a mailto-type share with a valid address opens the composer to that '
      'recipient (composeFromEmailAddress)',
      () {
        mailboxDashboardController.handleReceivingFileSharing([
          SharedMediaFile(path: 'user@example.com', type: SharedMediaType.mailto),
        ]);

        final arguments = capturedComposerArguments();
        expect(arguments.emailActionType, EmailActionType.composeFromEmailAddress);
        expect(arguments.listEmailAddress?.single.email, 'user@example.com');
      },
    );
  });

  group('handleGetAllComposerCacheSuccess:', () {
    setUp(() {
      when(mockTwakeAppManager.hasComposer).thenReturn(false);
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = testAccountId;
      clearInteractions(composerManager);
      clearInteractions(removeAllComposerCacheInteractor);
      clearInteractions(removeComposerCacheByIdInteractor);
    });

    test(
      'reopens the cached composers by index and keeps their snapshots, so a '
      'second reload during restore does not lose them',
      () {
        mailboxDashboardController.handleGetAllComposerCacheSuccess(
          GetAllComposerCacheSuccess([
            ComposerCache(composerId: 'second', composerIndex: 1),
            ComposerCache(composerId: 'first', composerIndex: 0),
          ]),
        );

        final reopened = verify(composerManager.addListComposer(captureAny))
            .captured
            .single as List<ComposerArguments>;
        expect(reopened.map((arguments) => arguments.composerId), ['first', 'second']);
        verifyNever(removeAllComposerCacheInteractor.execute(any, any));
        verifyNever(removeComposerCacheByIdInteractor.execute(any, any, any));
      },
    );
  });
  group('iOS notification tap:', () {
    late IOSNotificationManager iosNotificationManager;
    final emailId = EmailId(Id('e-1'));
    final session = DelegationFixtures.session();
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    VerificationResult verifyEmailFetched() => verify(getEmailByIdInteractor.execute(
          session,
          DelegationFixtures.aliceAccountId,
          emailId,
          properties: anyNamed('properties'),
        ));

    void verifyNoEmailFetched() =>
        verifyNever(getEmailByIdInteractor.execute(any, any, any, properties: anyNamed('properties')));

    void tapNotification() =>
        iosNotificationManager.setPendingCurrentEmailId(NotificationPayload(emailId: emailId));

    /// A live app, so the tap never reads a context an earlier test left behind.
    Future<void> startDashboard(WidgetTester tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpLocalizedApp(tester, container: container);
      Get.delete<MailboxDashBoardController>(force: true);
      Get.put(mailboxDashboardController);
      mailboxDashboardController.onReady();
    }

    setUp(() {
      iosNotificationManager = IOSNotificationManager();
      Get.put<IOSNotificationManager>(iosNotificationManager);
      when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
      // The mock is shared by the whole file, so calls of an earlier test must not count here.
      reset(getEmailByIdInteractor);
      when(getEmailByIdInteractor.execute(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((_) => const Stream.empty());
    });

    tearDown(() {
      Get.delete<IOSNotificationManager>();
      reset(getEmailByIdInteractor);
    });

    testWidgets('opens a tap that arrived before the session once the session loads', (tester) async {
      await startDashboard(tester);
      tapNotification();
      await tester.pump();
      verifyNoEmailFetched();

      mailboxDashboardController.handleReloaded(session);
      await tester.pump();

      verifyEmailFetched().called(1);
    }, variant: ios);

    testWidgets('SHOULD NOT open the same tap again on a later session re-read', (tester) async {
      await startDashboard(tester);
      tapNotification();
      mailboxDashboardController.handleReloaded(session);
      await tester.pump();
      verifyEmailFetched().called(1);

      mailboxDashboardController.handleReloaded(session);
      await tester.pump();

      verifyNoEmailFetched();
    }, variant: ios);

    testWidgets('opens a tap at once while the session is loaded', (tester) async {
      await startDashboard(tester);
      mailboxDashboardController.handleReloaded(session);
      await tester.pump();

      tapNotification();
      await tester.pump();

      verifyEmailFetched().called(1);
    }, variant: ios);

    group('when the fetched email arrives', () {
      late StreamController<Either<Failure, Success>> fetch;
      final email = PresentationEmail(id: emailId);

      Future<void> tapWhileLoaded(WidgetTester tester) async {
        fetch = StreamController();
        addTearDown(fetch.close);
        when(getEmailByIdInteractor.execute(any, any, any, properties: anyNamed('properties')))
            .thenAnswer((_) => fetch.stream);
        await startDashboard(tester);
        mailboxDashboardController.handleReloaded(session);
        tapNotification();
        await tester.pump();
      }

      testWidgets('opens it while its account is still shown', (tester) async {
        await tapWhileLoaded(tester);

        fetch.add(Right(GetEmailByIdSuccess(email)));
        await tester.pump();

        expect(mailboxDashboardController.selectedEmail.value, email);
      }, variant: ios);

      testWidgets('SHOULD NOT open it once another account switch started', (tester) async {
        await tapWhileLoaded(tester);
        (mailboxDashboardController.activeAccountSource as FakeActiveAccountSource).currentSwitchAttemptId++;

        fetch.add(Right(GetEmailByIdSuccess(email)));
        await tester.pump();

        expect(mailboxDashboardController.selectedEmail.value, isNull);
      }, variant: ios);
    });
  });

  group('switch account from a sign-in link:', () {
    late _DashboardSwitchDeepLinksManager deepLinksManager;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      deepLinksManager = _DashboardSwitchDeepLinksManager();
      Get.put<DeepLinksManager>(deepLinksManager);
      when(emailReceiveManager.pendingSharedFileInfo)
          .thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction)
          .thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
      when(authorizationInterceptors.authenticationType)
          .thenReturn(AuthenticationType.basic);

      // A controller left registered by an earlier group would make put a
      // no-op and skip onInit, which registers the deep link listener.
      Get.delete<MailboxDashBoardController>(force: true);
      Get.put(mailboxDashboardController);
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = testAccountId;
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      Get.delete<DeepLinksManager>();
    });

    test('SHOULD complete the confirmed switch only after the link sign-in completed', () async {
      deepLinksManager.pendingDeepLinkData.add(deepLinksManager.link);
      await pumpEventQueue();
      final confirmSwitch = deepLinksManager.onConfirmLogoutCallback;
      expect(confirmSwitch, isNotNull);

      var isDone = false;
      final switchFuture = confirmSwitch!(deepLinksManager.link).then((_) => isDone = true);
      await pumpEventQueue();

      expect(deepLinksManager.autoSignInCalls, 1);
      expect(isDone, isFalse);

      deepLinksManager.signIn.complete();
      await switchFuture;
      expect(isDone, isTrue);
    });
  });
}

/// Delivers a running-app sign-in link, keeps the dashboard switch callback,
/// and holds the link sign-in until the test completes [signIn].
class _DashboardSwitchDeepLinksManager extends DeepLinksManager {
  final link = OpenAppDeepLinkData(
    registrationUrl: 'https://sign-up.twake.app',
    jmapUrl: 'https://jmap.twake.app',
    username: 'bob@twake.app',
    accessToken: 'token-1',
  );
  final signIn = Completer<void>();
  OnDeepLinkConfirmLogoutCallback<OpenAppDeepLinkData>? onConfirmLogoutCallback;
  int autoSignInCalls = 0;

  @override
  Future<void> handleDeepLinksWhenAppRunning({
    required DeepLinkData? deepLinkData,
    required OnDeepLinkSuccessCallback onSuccessCallback,
    OnDeepLinkFailureCallback? onFailureCallback,
  }) async {
    if (deepLinkData != null) onSuccessCallback(deepLinkData);
  }

  @override
  Future<void> handleOpenAppDeepLinks({
    required OpenAppDeepLinkData openAppDeepLinkData,
    OnDeepLinkFailureCallback? onFailureCallback,
    OnAutoSignInViaDeepLinkSuccessCallback? onAutoSignInSuccessCallback,
    OnDeepLinkConfirmLogoutCallback<OpenAppDeepLinkData>? onConfirmLogoutCallback,
    UserName? username,
    bool isSignedIn = true,
    bool Function()? isCallerActive,
  }) async {
    this.onConfirmLogoutCallback = onConfirmLogoutCallback;
  }

  @override
  Future<void> autoSignInViaDeepLink({
    required OpenAppDeepLinkData openAppDeepLinkData,
    required OnAutoSignInViaDeepLinkSuccessCallback onAutoSignInSuccessCallback,
    required OnDeepLinkFailureCallback onFailureCallback,
  }) {
    autoSignInCalls++;
    return signIn.future;
  }
}

/// Starts the dashboard with real MailboxController and ThreadController on my account.
void startMailboxAndThreadControllers() {
  getEmailsInMailboxInteractor = MockGetEmailsInMailboxInteractor();

  when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
  when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
  when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));

  Get.put(mailboxDashboardController);
  mailboxDashboardController.onReady();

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
    refreshAllMailboxInteractor);
  mailboxController.onReady();

  Get.put<SearchEmailInteractor>(searchEmailInteractor);
  Get.put<SearchMoreEmailInteractor>(searchMoreEmailInteractor);
  threadController = ThreadController(
    getEmailsInMailboxInteractor,
    refreshChangesEmailsInMailboxInteractor,
    loadMoreEmailsInMailboxInteractor,
    getEmailByIdInteractor,
    cleanAndGetEmailsInMailboxInteractor);
  Get.put(threadController);

  advancedFilterController = AdvancedFilterController();

  mailboxDashboardController.sessionCurrent = testSession;
  mailboxDashboardController.filterMessageOption.value = FilterMessageOption.all;
  mailboxDashboardController.accountId.value = testAccountId;
}
