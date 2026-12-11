import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:rxdart/rxdart.dart' hide Rx;
import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart' hide SearchController, State;
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/email/domain/exceptions/email_exceptions.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/destination_picker/presentation/model/destination_picker_arguments.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_recent_search_latest_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/quick_search_email_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/save_recent_search_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/search_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/email_sort_order_type.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/search_email_filter.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/notifier/search_view_state_notifier.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart';
import 'package:tmail_ui_user/features/thread/data/model/email_change_response.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/features/thread/domain/state/search_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/search_more_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/clean_and_get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_load.dart';
import 'package:tmail_ui_user/features/base/action/ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/dashboard_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/action/mailbox_ui_action.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/load_more_emails_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/refresh_changes_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/load_more_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/refresh_changes_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/search/email/presentation/notifier/search_email_presentation_notifier.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_more_email_interactor.dart';
import 'package:tmail_ui_user/features/search/email/domain/execution/search_execution_intent.dart';
import 'package:tmail_ui_user/features/search/email/domain/model/search_email_result.dart';
import 'package:tmail_ui_user/features/search/email/domain/notifier/search_filter_notifier.dart';
import 'package:tmail_ui_user/features/search/email/domain/notifier/search_email_notifier.dart';
import 'package:tmail_ui_user/features/search/email/presentation/providers/search_executor_provider.dart';
import 'package:tmail_ui_user/features/search/email/presentation/search_email_controller.dart';
import 'package:tmail_ui_user/features/search/email/presentation/coordinator/get_search_email_layout_owner_registry.dart';
import 'package:tmail_ui_user/features/search/email/presentation/coordinator/search_email_layout_owner_registry.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_dispatch_context.dart';
import 'package:tmail_ui_user/features/search/email/presentation/service/search_execution_observer.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_pull_to_refresh_list_email_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/mail_list_shortcut_action_view_event.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_keyboard_shortcut_actions_extension.dart';
import 'package:tmail_ui_user/features/base/shortcut/mail/mail_list_action_shortcut_type.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/auto_load_more_policy.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/loading_more_status.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/route_arguments_recorder.dart';
import '../../../../fixtures/session_fixtures.dart';
import 'thread_controller_test.mocks.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

class _NoOpSearchObserver implements SearchExecutionObserver {
  @override
  void onNewSearchStarted() {}

  @override
  void onSearchFailure(Object error, {bool isReplay = false}) {}

  @override
  void onSearchLoading() {}

  @override
  void onSearchResult(
    SearchEmailResult result, {
    required bool isFreshResult,
  }) {}
}

class _TestSearchEmailLayoutOwnerRegistry
    extends SearchEmailLayoutOwnerRegistry {
  @override
  bool tryPrepareForSearchHandoff() => true;
}

class _ConfigurableSearchEmailLayoutOwnerRegistry
    extends SearchEmailLayoutOwnerRegistry {
  bool canPrepare = false;

  @override
  bool tryPrepareForSearchHandoff() => canPrepare;
}

class _ThreadControllerWithCollapseThreads extends ThreadController {
  _ThreadControllerWithCollapseThreads(
    super.getEmailsInMailboxInteractor,
    super.refreshChangesEmailsInMailboxInteractor,
    super.loadMoreEmailsInMailboxInteractor,
    super.getEmailByIdInteractor,
    super.cleanAndGetEmailsInMailboxInteractor, {
    required this.collapseThreads,
  });

  final bool collapseThreads;

  @override
  bool get shouldCollapseThreads => collapseThreads;
}

class _MockQuickSearchEmailInteractor extends Mock
    implements QuickSearchEmailInteractor {}

class _MockSaveRecentSearchInteractor extends Mock
    implements SaveRecentSearchInteractor {}

class _MockGetAllRecentSearchLatestInteractor extends Mock
    implements GetAllRecentSearchLatestInteractor {}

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
  // Thread controller mock specs
  MockSpec<NetworkConnectionController>(fallbackGenerators: fallbackGenerators),
  MockSpec<SearchController>(fallbackGenerators: fallbackGenerators),
  MockSpec<MailboxDashBoardController>(fallbackGenerators: fallbackGenerators),
  MockSpec<GetEmailsInMailboxInteractor>(),
  MockSpec<RefreshChangesEmailsInMailboxInteractor>(),
  MockSpec<LoadMoreEmailsInMailboxInteractor>(),
  MockSpec<SearchEmailInteractor>(),
  MockSpec<SearchMoreEmailInteractor>(),
  MockSpec<GetEmailByIdInteractor>(),
  MockSpec<CleanAndGetEmailsInMailboxInteractor>(),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Declaration thread controller
  late ThreadController threadController;
  late MockNetworkConnectionController mockNetworkConnectionController;
  late MockSearchController mockSearchController;
  late MockMailboxDashBoardController mockMailboxDashBoardController;
  late MockGetEmailsInMailboxInteractor mockGetEmailsInMailboxInteractor;
  late MockRefreshChangesEmailsInMailboxInteractor mockRefreshChangesEmailsInMailboxInteractor;
  late MockLoadMoreEmailsInMailboxInteractor mockLoadMoreEmailsInMailboxInteractor;
  late MockSearchEmailInteractor mockSearchEmailInteractor;
  late MockSearchMoreEmailInteractor mockSearchMoreEmailInteractor;
  late MockGetEmailByIdInteractor mockGetEmailByIdInteractor;
  late MockCleanAndGetEmailsInMailboxInteractor mockCleanAndGetEmailsInMailboxInteractor;

  // Declaration base controller
  late MockCachingManager mockCachingManager;
  late MockLanguageCacheManager mockLanguageCacheManager;
  late MockAuthorizationInterceptors mockAuthorizationInterceptors;
  late MockDynamicUrlInterceptors mockDynamicUrlInterceptors;
  late MockDeleteCredentialInteractor mockDeleteCredentialInteractor;
  late MockLogoutOidcInteractor mockLogoutOidcInteractor;
  late MockDeleteAuthorityOidcInteractor mockDeleteAuthorityOidcInteractor;
  late MockAppToast mockAppToast;
  late MockImagePaths mockImagePaths;
  late MockResponsiveUtils mockResponsiveUtils;
  late MockUuid mockUuid;
  late MockToastManager mockToastManager;
  late MockTwakeAppManager mockTwakeAppManager;

  setUpAll(() {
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
    mockImagePaths = MockImagePaths();
    mockResponsiveUtils = MockResponsiveUtils();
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
    Get.put<ImagePaths>(mockImagePaths);
    Get.put<ResponsiveUtils>(mockResponsiveUtils);
    Get.put<Uuid>(mockUuid);
    Get.put<ToastManager>(mockToastManager);
    Get.put<TwakeAppManager>(mockTwakeAppManager);

    // Mock thread controller
    mockNetworkConnectionController = MockNetworkConnectionController();
    mockSearchController = MockSearchController();
    mockMailboxDashBoardController = MockMailboxDashBoardController();
    mockGetEmailsInMailboxInteractor = MockGetEmailsInMailboxInteractor();
    mockRefreshChangesEmailsInMailboxInteractor = MockRefreshChangesEmailsInMailboxInteractor();
    mockLoadMoreEmailsInMailboxInteractor = MockLoadMoreEmailsInMailboxInteractor();
    mockSearchEmailInteractor = MockSearchEmailInteractor();
    mockSearchMoreEmailInteractor = MockSearchMoreEmailInteractor();
    mockGetEmailByIdInteractor = MockGetEmailByIdInteractor();
    mockCleanAndGetEmailsInMailboxInteractor = MockCleanAndGetEmailsInMailboxInteractor();

    Get.put<NetworkConnectionController>(mockNetworkConnectionController);
    Get.put<SearchController>(mockSearchController);
    Get.put<MailboxDashBoardController>(mockMailboxDashBoardController);
    final source = ActiveAccountSourceFixtures.put(SessionFixtures.aliceSession);
    when(mockMailboxDashBoardController.activeAccountId)
        .thenAnswer((_) => source.accountId);
    // The central executor resolves these via Get.find, not the controller ctor.
    Get.put<SearchEmailInteractor>(mockSearchEmailInteractor);
    Get.put<SearchMoreEmailInteractor>(mockSearchMoreEmailInteractor);

  threadController = ThreadController(
      mockGetEmailsInMailboxInteractor,
      mockRefreshChangesEmailsInMailboxInteractor,
      mockLoadMoreEmailsInMailboxInteractor,
      mockGetEmailByIdInteractor,
      mockCleanAndGetEmailsInMailboxInteractor,
    );
  });

  ThreadController createThreadControllerForSearchLayoutTest({
    SearchEmailLayoutOwnerRegistry? mobileOwnerRegistry,
  }) {
    final controller = ThreadController(
      mockGetEmailsInMailboxInteractor,
      mockRefreshChangesEmailsInMailboxInteractor,
      mockLoadMoreEmailsInMailboxInteractor,
      mockGetEmailByIdInteractor,
      mockCleanAndGetEmailsInMailboxInteractor,
      searchEmailLayoutOwnerRegistry: mobileOwnerRegistry ??
          const GetSearchEmailLayoutOwnerRegistry(),
    );
    addTearDown(() {
      PlatformInfo.isTestingForWeb = false;
      controller.onClose();
    });
    return controller;
  }

  group('ThreadController::test', () {
    group('validateListEmailsLoadMore::test', () {
      final MailboxId selectedMailboxId = MailboxId(Id('mailboxA'));
      final emailsInCurrentMailbox = <PresentationEmail>[];

      test('SHOULD returns filtered and synced emails', () {
        // Arrange
        final emailList = [
          PresentationEmail(
            id: EmailId(Id('email1')),
            mailboxIds: {MailboxId(Id('mailbox1')): true}),
          PresentationEmail(
            id: EmailId(Id('email2')),
            mailboxIds: {selectedMailboxId: true}),
          PresentationEmail(
            id: EmailId(Id('email3')),
            mailboxIds: {selectedMailboxId: true}),
        ];

        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(PresentationMailbox(selectedMailboxId)));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList(emailsInCurrentMailbox));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        // Act
        final result = threadController.validateListEmailsLoadMore(emailList);

        // Assert
        expect(result.length, 2);
        expect(
          result.map((e) => e.id).toList(),
          containsAll([EmailId(Id('email2')), EmailId(Id('email3'))]));
      });

      test('SHOULD filters out duplicated emails', () {
        // Arrange
        final emailList = [
          PresentationEmail(
            id: EmailId(Id('email1')),
            mailboxIds: {MailboxId(Id('mailbox1')): true}),
          PresentationEmail(
            id: EmailId(Id('email2')),
            mailboxIds: {selectedMailboxId: true}),
        ];
        emailsInCurrentMailbox.add(
          PresentationEmail(
            id: EmailId(Id('email2')),
            mailboxIds: {selectedMailboxId: true}));

        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(PresentationMailbox(selectedMailboxId)));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList(emailsInCurrentMailbox));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        // Act
        final result = threadController.validateListEmailsLoadMore(emailList);

        // Assert
        expect(result.length, 0);
      });

      test('SHOULD handles empty emailList', () {
        // Arrange
        final emailList = <PresentationEmail>[];

        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(PresentationMailbox(selectedMailboxId)));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList(emailsInCurrentMailbox));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        // Act
        final result = threadController.validateListEmailsLoadMore(emailList);

        // Assert
        expect(result.isEmpty, isTrue);
      });
    });

    group('search execution', () {

      testWidgets(
        'WHEN web search receives an email state change '
        'THEN the mailbox cache refresh is still executed',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));

          final emailAction = Rxn<EmailUIAction>();
          final cacheController = ThreadController(
            mockGetEmailsInMailboxInteractor,
            mockRefreshChangesEmailsInMailboxInteractor,
            mockLoadMoreEmailsInMailboxInteractor,
            mockGetEmailByIdInteractor,
            mockCleanAndGetEmailsInMailboxInteractor,
          );
          addTearDown(() {
            cacheController.onClose();
            PlatformInfo.isTestingForWeb = false;
          });

          when(mockMailboxDashBoardController.sessionCurrent)
              .thenReturn(SessionFixtures.aliceSession);
          when(mockMailboxDashBoardController.accountId)
              .thenReturn(Rxn(AccountFixtures.aliceAccountId));
          when(mockMailboxDashBoardController.currentEmailState)
              .thenReturn(jmap.State('old-state'));
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(null));
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.emailUIAction)
              .thenReturn(emailAction);
          when(mockMailboxDashBoardController.dashBoardAction)
              .thenReturn(Rxn(null));
          when(mockMailboxDashBoardController.viewState)
              .thenReturn(Rx(Right(UIState.idle)));
          when(mockMailboxDashBoardController.filterMessageOption)
              .thenReturn(Rx(FilterMessageOption.all));
          when(mockMailboxDashBoardController.mapMailboxById)
              .thenReturn({});
          when(mockMailboxDashBoardController.trashSpamMailboxIds)
              .thenReturn(null);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          when(mockRefreshChangesEmailsInMailboxInteractor.execute(
            any,
            any,
            any,
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: anyNamed('collapseThreads'),
          )).thenAnswer((_) => Stream.value(
                Right(RefreshChangesAllEmailSuccess(emailList: const [])),
              ));

          cacheController.onInit();
          emailAction.value = RefreshChangeEmailAction(
            newState: jmap.State('new-state'),
          );

          await untilCalled(mockRefreshChangesEmailsInMailboxInteractor.execute(
            any,
            any,
            any,
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: anyNamed('collapseThreads'),
          ));

          verify(mockRefreshChangesEmailsInMailboxInteractor.execute(
            SessionFixtures.aliceSession,
            AccountFixtures.aliceAccountId,
            jmap.State('old-state'),
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: anyNamed('collapseThreads'),
          )).called(1);
        },
      );

      testWidgets(
        'WHEN thread controller in searching\n'
        'AND a new search is triggered\n'
        'THEN `SearchEmailInteractor` is invoked via a new search with no filter leak\n'
        'AND `mailboxDashBoardController.emailsInCurrentMailbox` should be cleared',
      (tester) async {
        // Arrange
        PlatformInfo.isTestingForWeb = true;
        // Web desktop inline search: the thread list owns the search results.
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
        final emailList = [
          PresentationEmail(
            id: EmailId(Id('email1')),
            subject: 'hello'),
          PresentationEmail(
            id: EmailId(Id('email2')),
            subject: 'hello')
        ];

        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList(emailList));
        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.dashBoardAction).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.emailUIAction).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.unread));
        when(mockMailboxDashBoardController.trashSpamMailboxIds).thenReturn(null);
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
        when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList([]));
        when(mockMailboxDashBoardController.isSelectionEnabled()).thenReturn(false);
        when(mockSearchController.isSearchEmailRunning).thenReturn(true);
        when(mockSearchController.searchQuery).thenReturn(null);
        when(mockSearchController.committedSearchFilter)
            .thenReturn(SearchEmailFilter.initial());
        when(mockSearchEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          position: anyNamed('position'),
          sort:anyNamed('sort'),
          filter: anyNamed('filter'),
          collapseThreads: anyNamed('collapseThreads'),
          properties: anyNamed('properties'),
          needRefreshSearchState: anyNamed('needRefreshSearchState'),
        )).thenAnswer((_) => Stream.value(Right(SearchEmailSuccess(emailList))));

        // Act
        threadController.onInit();
        threadController.searchEmail();

        await untilCalled(mockSearchEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          position: anyNamed('position'),
          sort:anyNamed('sort'),
          filter: anyNamed('filter'),
          collapseThreads: anyNamed('collapseThreads'),
          properties: anyNamed('properties'),
          needRefreshSearchState: anyNamed('needRefreshSearchState'),
        ));

        // Assert — new search with an empty committed filter carries no leak.
        verify(mockSearchEmailInteractor.execute(
          SessionFixtures.aliceSession,
          AccountFixtures.aliceAccountId,
          limit: anyNamed('limit'),
          position: anyNamed('position'),
          sort: anyNamed('sort'),
          filter: null,
          collapseThreads: anyNamed('collapseThreads'),
          properties: anyNamed('properties'),
        )).called(1);
        expect(mockMailboxDashBoardController.emailsInCurrentMailbox.isEmpty, isTrue);
        expect(mockMailboxDashBoardController.emailsInCurrentMailbox.length, equals(0));
        PlatformInfo.isTestingForWeb = false;
      });
    });

    group('_registerObxStreamListener test:', () {
      late ThreadController obxListenerController;
      late Rxn<UIAction> dashBoardAction;
      late Rxn<PresentationMailbox> selectedMailboxOfTest;

      setUp(() {
        dashBoardAction = Rxn<UIAction>();
        obxListenerController = ThreadController(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
        );
      });

      tearDown(() {
        obxListenerController.onClose();
        // Stubs of a stale-result test hand out closed single-use streams, so the next test resets them.
        when(_fetchEmailsOf(mockGetEmailsInMailboxInteractor, any)).thenAnswer((_) => const Stream.empty());
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any)).thenAnswer((_) => const Stream.empty());
        when(mockGetEmailByIdInteractor.execute(
          any,
          any,
          any,
          properties: anyNamed('properties'),
          mailboxContain: anyNamed('mailboxContain'),
        )).thenAnswer((_) => const Stream.empty());
        when(mockCleanAndGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
        )).thenAnswer((_) => const Stream.empty());
        clearInteractions(mockLoadMoreEmailsInMailboxInteractor);
        clearInteractions(mockGetEmailByIdInteractor);
        clearInteractions(mockCleanAndGetEmailsInMailboxInteractor);
      });

      Stream<Either<Failure, Success>> fetchEmailsOf(dynamic accountId) =>
          mockGetEmailsInMailboxInteractor.execute(
            any,
            accountId,
            limit: anyNamed('limit'),
            sort: anyNamed('sort'),
            emailFilter: anyNamed('emailFilter'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            useCache: anyNamed('useCache'),
            forceEmailQuery: anyNamed('forceEmailQuery'),
            collapseThreads: anyNamed('collapseThreads'),
            getLatestChanges: false,
          );

      Future<void> changeSelectedMailbox() async {
        final selectedMailbox = selectedMailboxOfTest = Rxn(PresentationMailbox(MailboxId(Id('mailbox-before-id'))));
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(selectedMailbox);
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.dashBoardAction).thenReturn(dashBoardAction);
        when(mockMailboxDashBoardController.emailUIAction).thenReturn(Rxn());
        when(mockMailboxDashBoardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList());
        when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
        when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
        when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.all));

        obxListenerController.onInit();
        selectedMailbox.value = PresentationMailbox(MailboxId(Id('mailbox-after-id')));
        await untilCalled(fetchEmailsOf(any));
      }

      test(
        'should call _getEmailsInMailboxInteractor.execute with getLatestChanges is false '
        'when mailboxDashBoardController.selectedMailbox updated',
      () async {
        await changeSelectedMailbox();

        verify(fetchEmailsOf(any));
      });

      test('should fetch the emails of the shown account, not of my own', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);

        await changeSelectedMailbox();

        verify(fetchEmailsOf(DelegationFixtures.bobAccountId));
      });

      test('reports the email list it loads with its switch attempt', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;

        await changeSelectedMailbox();

        final (kind, load) = source.reportedLoads.last;
        expect(kind, ShownAccountLoadKind.emailList);
        expect(load.attemptId, source.currentSwitchAttemptId);
      });

      test('the emails of an account shown before never reach the list once another one is shown', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        final bobEmails = StreamController<Either<Failure, Success>>();
        addTearDown(bobEmails.close);
        when(fetchEmailsOf(any)).thenAnswer((_) => bobEmails.stream);
        await changeSelectedMailbox();
        clearInteractions(mockMailboxDashBoardController);

        source.show(DelegationFixtures.carolAccountId);
        bobEmails.add(Right(GetAllEmailSuccess(
          emailList: [PresentationEmail(id: EmailId(Id('bob-email')))],
          currentMailboxId: MailboxId(Id('mailbox-after-id')),
        )));
        await pumpEventQueue();

        verifyNever(mockMailboxDashBoardController.updateEmailList(any));
      });

      test('a pull to refresh of an account shown before never reaches the list once another one is shown',
          () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        await changeSelectedMailbox();
        final bobEmails = StreamController<Either<Failure, Success>>();
        addTearDown(bobEmails.close);
        when(mockCleanAndGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
        )).thenAnswer((_) => bobEmails.stream);
        await obxListenerController.cleanAndGetAllEmailAction();
        clearInteractions(mockMailboxDashBoardController);

        source.show(DelegationFixtures.carolAccountId);
        bobEmails.add(Right(GetAllEmailSuccess(
          emailList: [PresentationEmail(id: EmailId(Id('bob-email')))],
          currentMailboxId: MailboxId(Id('mailbox-after-id')),
        )));
        await pumpEventQueue();

        verifyNever(mockMailboxDashBoardController.updateEmailList(any));
      });

      test('a page loaded for an account shown before is never added once another one is shown', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        await changeSelectedMailbox();
        final bobPage = StreamController<Either<Failure, Success>>();
        addTearDown(bobPage.close);
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any)).thenAnswer((_) => bobPage.stream);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        obxListenerController.canLoadMore = true;
        obxListenerController.handleLoadMoreEmailsRequest();
        expect(obxListenerController.loadingMoreStatus.value, LoadingMoreStatus.running);

        source.show(DelegationFixtures.carolAccountId);
        bobPage.add(Right(LoadMoreEmailsSuccess([
          PresentationEmail(
            id: EmailId(Id('bob-older-email')),
            mailboxIds: {MailboxId(Id('mailbox-after-id')): true},
          ),
        ], serverEmailCount: 1)));
        await pumpEventQueue();

        expect(mockMailboxDashBoardController.emailsInCurrentMailbox, isEmpty);
      });

      test('an email opened for an account shown before is never shown, and the list shows again', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        await changeSelectedMailbox();
        final bobEmail = StreamController<Either<Failure, Success>>();
        addTearDown(bobEmail.close);
        when(mockGetEmailByIdInteractor.execute(
          any,
          any,
          any,
          properties: anyNamed('properties'),
          mailboxContain: anyNamed('mailboxContain'),
        )).thenAnswer((_) => bobEmail.stream);
        dashBoardAction.value = OpenEmailWithoutMailboxFromLocationBar(EmailId(Id('bob-email')));
        bobEmail.add(Right(GetEmailByIdLoading()));
        await pumpEventQueue();
        expect(obxListenerController.openingEmail.value, isTrue);
        clearInteractions(mockMailboxDashBoardController);

        source.show(DelegationFixtures.carolAccountId);
        selectedMailboxOfTest.value = null;
        bobEmail.add(Right(GetEmailByIdSuccess(PresentationEmail(id: EmailId(Id('bob-email'))))));
        await pumpEventQueue();

        expect(obxListenerController.openingEmail.value, isFalse);
        verifyNever(mockMailboxDashBoardController.setSelectedMailbox(any));
        verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
      });
    });

    group('mail list shortcuts during a switch:', () {
      late StreamController<MailListShortcutActionViewEvent> shortcutEvents;
      late List<MailListShortcutActionViewEvent> sentEvents;

      setUp(() {
        shortcutEvents = StreamController<MailListShortcutActionViewEvent>();
        sentEvents = [];
        shortcutEvents.stream.listen(sentEvents.add);
        threadController.shortcutActionEventController = shortcutEvents;
        // One read and one unread email, so every shortcut has an action on them.
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList([
          PresentationEmail(id: EmailId(Id('email-of-old-account')), selectMode: SelectMode.ACTIVE),
          PresentationEmail(
            id: EmailId(Id('read-email-of-old-account')),
            keywords: {KeyWordIdentifier.emailSeen: true},
            selectMode: SelectMode.ACTIVE,
          ),
        ]));
      });

      tearDown(() {
        threadController.shortcutActionEventController = null;
        shortcutEvents.close();
      });

      test('acts on the selected emails while a folder is shown', () async {
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(MailboxId(Id('inbox-id')))));

        threadController.handleMailListShortcutAction(MailListActionShortcutType.delete);
        await pumpEventQueue();

        expect(sentEvents.single.listPresentationEmail.map((email) => email.id), [
          EmailId(Id('email-of-old-account')),
          EmailId(Id('read-email-of-old-account')),
        ]);
      });

      for (final shortcut in MailListActionShortcutType.values) {
        test('${shortcut.name} does nothing once a switch unselected the folder of the old account', () async {
          when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn());

          threadController.handleMailListShortcutAction(shortcut);
          await pumpEventQueue();

          expect(sentEvents, isEmpty);
        });
      }

      test('a focus move away from the list still lets a pending shortcut fire', () {
        fakeAsync((async) {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);

          final fired = <MailListShortcutActionViewEvent>[];
          threadController.shortcutActionEventController =
              StreamController<MailListShortcutActionViewEvent>();
          threadController.shortcutActionEventSubscription = threadController
              .shortcutActionEventController!
              .stream
              .debounceTime(const Duration(milliseconds: 300))
              .listen(fired.add);

          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(PresentationMailbox(MailboxId(Id('inbox-id')))));
          threadController.handleMailListShortcutAction(MailListActionShortcutType.delete);
          threadController.clearMailShortcutFocus();
          async.elapse(const Duration(milliseconds: 300));

          expect(fired, hasLength(1));
        });
      });

      test('DropPendingMailListShortcutsAction drops a pending shortcut and keeps later ones', () {
        fakeAsync((async) {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);

          final dashBoardAction = Rxn<UIAction>();
          final controller = ThreadController(
            mockGetEmailsInMailboxInteractor,
            mockRefreshChangesEmailsInMailboxInteractor,
            mockLoadMoreEmailsInMailboxInteractor,
            mockGetEmailByIdInteractor,
            mockCleanAndGetEmailsInMailboxInteractor,
          );
          addTearDown(controller.onClose);

          when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
          when(mockMailboxDashBoardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(PresentationMailbox(MailboxId(Id('inbox-id')))));
          when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.dashBoardAction).thenReturn(dashBoardAction);
          when(mockMailboxDashBoardController.emailUIAction).thenReturn(Rxn());
          when(mockMailboxDashBoardController.viewState).thenReturn(Rx(Right(UIState.idle)));
          when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList([
            PresentationEmail(id: EmailId(Id('email-of-old-account')), selectMode: SelectMode.ACTIVE),
            PresentationEmail(
              id: EmailId(Id('read-email-of-old-account')),
              keywords: {KeyWordIdentifier.emailSeen: true},
              selectMode: SelectMode.ACTIVE,
            ),
          ]));
          when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
          when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
          when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.all));
          when(mockMailboxDashBoardController.clearDashBoardAction()).thenAnswer((_) {
            dashBoardAction.value = null;
          });

          controller.onInit();
          controller.onKeyboardShortcutInit();

          controller.handleMailListShortcutAction(MailListActionShortcutType.markAsRead);
          dashBoardAction.value = DropPendingMailListShortcutsAction();
          async.elapse(Duration.zero);
          async.elapse(const Duration(milliseconds: 300));
          verifyNever(
            mockMailboxDashBoardController.markAsReadSelectedMultipleEmail(any, any),
          );

          controller.handleMailListShortcutAction(MailListActionShortcutType.markAsRead);
          async.elapse(const Duration(milliseconds: 300));
          verify(
            mockMailboxDashBoardController.markAsReadSelectedMultipleEmail(any, any),
          ).called(1);
        });
      });

      test('DropPendingMailListShortcutsAction drops a shortcut mid-debounce and keeps later ones', () {
        fakeAsync((async) {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);

          final dashBoardAction = Rxn<UIAction>();
          final controller = ThreadController(
            mockGetEmailsInMailboxInteractor,
            mockRefreshChangesEmailsInMailboxInteractor,
            mockLoadMoreEmailsInMailboxInteractor,
            mockGetEmailByIdInteractor,
            mockCleanAndGetEmailsInMailboxInteractor,
          );
          addTearDown(controller.onClose);

          when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
          when(mockMailboxDashBoardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(PresentationMailbox(MailboxId(Id('inbox-id')))));
          when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.dashBoardAction).thenReturn(dashBoardAction);
          when(mockMailboxDashBoardController.emailUIAction).thenReturn(Rxn());
          when(mockMailboxDashBoardController.viewState).thenReturn(Rx(Right(UIState.idle)));
          when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(RxList([
            PresentationEmail(id: EmailId(Id('email-of-old-account')), selectMode: SelectMode.ACTIVE),
            PresentationEmail(
              id: EmailId(Id('read-email-of-old-account')),
              keywords: {KeyWordIdentifier.emailSeen: true},
              selectMode: SelectMode.ACTIVE,
            ),
          ]));
          when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
          when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
          when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.all));
          when(mockMailboxDashBoardController.clearDashBoardAction()).thenAnswer((_) {
            dashBoardAction.value = null;
          });

          controller.onInit();
          controller.onKeyboardShortcutInit();

          controller.handleMailListShortcutAction(MailListActionShortcutType.markAsRead);
          async.elapse(const Duration(milliseconds: 150));
          dashBoardAction.value = DropPendingMailListShortcutsAction();
          async.elapse(Duration.zero);
          async.elapse(const Duration(milliseconds: 300));
          verifyNever(
            mockMailboxDashBoardController.markAsReadSelectedMultipleEmail(any, any),
          );

          controller.handleMailListShortcutAction(MailListActionShortcutType.markAsRead);
          async.elapse(const Duration(milliseconds: 300));
          verify(
            mockMailboxDashBoardController.markAsReadSelectedMultipleEmail(any, any),
          ).called(1);
        });
      });
    });

    group('email actions in the shown account:', () {
      test('moveToSpam moves the email of the shown account, not of my own', () {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.spamMailboxId).thenReturn(MailboxId(Id('spam-id')));

        threadController.moveToSpam(
          PresentationEmail(id: EmailId(Id('email-1'))),
          mailboxContain: PresentationMailbox(MailboxId(Id('inbox-id'))),
        );

        verify(mockMailboxDashBoardController.moveToMailbox(
          any,
          DelegationFixtures.bobAccountId,
          any,
          any,
        )).called(1);
      });

      test('moveToTrash moves the email of the shown account, not of my own', () {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.mapDefaultMailboxIdByRole)
            .thenReturn({PresentationMailbox.roleTrash: MailboxId(Id('trash-id'))});

        threadController.moveToTrash(
          PresentationEmail(id: EmailId(Id('email-1'))),
          mailboxContain: PresentationMailbox(MailboxId(Id('inbox-id'))),
        );

        verify(mockMailboxDashBoardController.moveToMailbox(
          any,
          DelegationFixtures.bobAccountId,
          any,
          any,
        )).called(1);
      });

      test('unSpam moves the email of the shown account back to its inbox, not of my own', () {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.spamMailboxId).thenReturn(MailboxId(Id('spam-id')));
        when(mockMailboxDashBoardController.getMailboxIdByRole(PresentationMailbox.roleInbox))
            .thenReturn(MailboxId(Id('inbox-id')));

        threadController.unSpam(PresentationEmail(id: EmailId(Id('email-1'))));

        verify(mockMailboxDashBoardController.moveToMailbox(
          any,
          DelegationFixtures.bobAccountId,
          any,
          any,
        )).called(1);
      });

      testWidgets('moveToMailbox opens the folder picker on the shown account, not on my own', (tester) async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.destinationPicker);

        threadController.moveToMailbox(
          PresentationEmail(id: EmailId(Id('email-1'))),
          mailboxContain: PresentationMailbox(MailboxId(Id('inbox-id'))),
        );
        await tester.pumpAndSettle();

        expect((recorder.arguments as DestinationPickerArguments).accountId, DelegationFixtures.bobAccountId);
      });

      test('pull to refresh reloads the emails of the shown account, not of my own', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        when(mockMailboxDashBoardController.sessionCurrent).thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn());
        when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.all));

        await threadController.cleanAndGetAllEmailAction();

        verify(mockCleanAndGetEmailsInMailboxInteractor.execute(
          any,
          DelegationFixtures.bobAccountId,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
        )).called(1);
      });
    });

    group('email of a start URL missing from the shown account:', () {
      test('opens Inbox of a shown delegated account', () {
        ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: DelegationFixtures.bobAccountId,
        );

        threadController.handleFailureViewState(GetEmailByIdFailure(NotFoundEmailException()));

        verify(mockMailboxDashBoardController.dispatchMailboxUIAction(
          argThat(isA<SystemBackToInboxAction>()),
        )).called(1);
      });

      Future<void> failToOpenEmailOf(
        WidgetTester tester,
        AccountId shownAccountId,
        GetEmailByIdFailure failure,
      ) async {
        ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: shownAccountId,
        );
        await tester.pumpWidget(GetMaterialApp(
          getPages: [GetPage(name: AppRoutes.unknownRoutePage, page: () => const SizedBox.shrink())],
          home: const SizedBox.shrink(),
        ));
        addTearDown(() => Get.routing.current = '');

        threadController.handleFailureViewState(failure);
        await tester.pumpAndSettle();
      }

      testWidgets('opens the unknown page of a shown delegated account when fetching the email fails for another reason', (tester) async {
        await failToOpenEmailOf(
          tester,
          DelegationFixtures.bobAccountId,
          GetEmailByIdFailure(const NoNetworkError()),
        );

        expect(Get.currentRoute, AppRoutes.unknownRoutePage);
        verifyNever(mockMailboxDashBoardController.dispatchMailboxUIAction(any));
      });

      testWidgets('opens the unknown page of mine', (tester) async {
        await failToOpenEmailOf(
          tester,
          DelegationFixtures.aliceAccountId,
          GetEmailByIdFailure(NotFoundEmailException()),
        );

        expect(Get.currentRoute, AppRoutes.unknownRoutePage);
        verifyNever(mockMailboxDashBoardController.dispatchMailboxUIAction(any));
      });
    });

    group('limitEmailFetched::test', () {
      late RxList<PresentationEmail> emailsRxList;
      late ThreadController limitEmailFetchedController;

      setUp(() {
        emailsRxList = RxList<PresentationEmail>();

        limitEmailFetchedController = ThreadController(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
        );

        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.dashBoardAction).thenReturn(Rxn());
        when(mockMailboxDashBoardController.emailUIAction).thenReturn(Rxn());
        when(mockMailboxDashBoardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(emailsRxList);
        when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
        when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
        when(mockMailboxDashBoardController.filterMessageOption).thenReturn(Rx(FilterMessageOption.all));
        limitEmailFetchedController.onInit();
      });

      tearDown(() {
        limitEmailFetchedController.onClose();
      });

      List<PresentationEmail> generateEmails(int count, {String prefix = 'email'}) {
        return List.generate(
          count,
          (i) => PresentationEmail(id: EmailId(Id('$prefix$i'))),
        );
      }

      test(
        'SHOULD return defaultLimit\n'
        'WHEN no emails loaded',
      () {
        // Assert
        expect(limitEmailFetchedController.limitEmailFetched, ThreadConstants.defaultLimit);
      });

      test(
        'SHOULD return email count\n'
        'WHEN emails are loaded into the list',
      () {
        // Act
        emailsRxList.addAll(generateEmails(40));

        // Assert
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(40));
      });

      test(
        'SHOULD retain peak count\n'
        'WHEN emails are bulk deleted from the list',
      () {
        // Arrange
        emailsRxList.addAll(generateEmails(40));

        // Act - simulate bulk delete (removeWhere)
        emailsRxList.removeRange(0, 20);

        // Assert - peak should still be 40, not 20
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(40));
      });

      test(
        'SHOULD reset to defaultLimit\n'
        'WHEN resetToOriginalValue is called (mailbox switch)',
      () {
        // Arrange
        emailsRxList.addAll(generateEmails(40));
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(40));

        // Act
        limitEmailFetchedController.resetToOriginalValue();

        // Assert
        expect(limitEmailFetchedController.limitEmailFetched, ThreadConstants.defaultLimit);
      });

      test(
        'SHOULD track peak across load-more then delete\n'
        'WHEN emails are loaded incrementally and then partially deleted',
      () {
        // Arrange - simulate initial load + 2 load-mores
        emailsRxList.addAll(generateEmails(20, prefix: 'init'));
        emailsRxList.addAll(generateEmails(20, prefix: 'more1'));
        emailsRxList.addAll(generateEmails(20, prefix: 'more2'));
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(60));

        // Act - delete 30 emails
        emailsRxList.removeRange(0, 30);

        // Assert - peak was 60
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(60));
      });

      test(
        'SHOULD reset between mailbox switches\n'
        'WHEN switching to a mailbox with fewer emails',
      () {
        // Arrange - first mailbox has 40 emails
        emailsRxList.addAll(generateEmails(40));
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(40));

        // Act - switch mailbox (reset) then load fewer emails
        limitEmailFetchedController.resetToOriginalValue();
        emailsRxList.addAll(generateEmails(25, prefix: 'new'));

        // Assert - peak should be 25, not stale 40
        expect(limitEmailFetchedController.limitEmailFetched, UnsignedInt(25));
      });

      test(
        'SHOULD stay at one page\n'
        'WHEN the list holds fewer emails than a page',
      () {
        emailsRxList.addAll(generateEmails(3));

        expect(limitEmailFetchedController.limitEmailFetched, ThreadConstants.defaultLimit);
      });
    });

    group('shouldAutoLoadMoreByScrollExtent unit test:', () {
      test(
        'GIVEN maxScrollExtent is 0 '
        'WHEN content exactly fills the viewport '
        'THEN SHOULD return true',
      () {
        expect(AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(0), isTrue);
      });

      test(
        'GIVEN maxScrollExtent is positive '
        'WHEN content overflows the viewport '
        'THEN SHOULD return false',
      () {
        expect(AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(1), isFalse);
      });

      test(
        'GIVEN maxScrollExtent is 785 with viewport 816 '
        'WHEN content fills between 1× and 2× the viewport (large-screen device) '
        'THEN SHOULD return false to prevent infinite load-more loop',
      () {
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(785.0459770114941),
          isFalse,
        );
      });
    });

    group('shouldAutoLoadMoreByScrollExtent widget test:', () {
      testWidgets(
        'GIVEN a ListView whose content overflows the viewport '
        'THEN maxScrollExtent > 0 and SHOULD return false',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            height: 500,
            child: ListView.builder(
              controller: scrollController,
              itemCount: 20,
              itemBuilder: (_, __) => const SizedBox(height: 80),
            ),
          ),
        ));

        final maxScroll = scrollController.position.maxScrollExtent;
        expect(maxScroll, greaterThan(0));
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(maxScroll),
          isFalse,
        );
      });

      testWidgets(
        'GIVEN a ListView whose content does not fill the viewport '
        'THEN maxScrollExtent == 0 and SHOULD return true',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            height: 500,
            child: ListView.builder(
              controller: scrollController,
              itemCount: 3,
              itemBuilder: (_, __) => const SizedBox(height: 80),
            ),
          ),
        ));

        final maxScroll = scrollController.position.maxScrollExtent;
        expect(maxScroll, 0.0);
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByScrollExtent(maxScroll),
          isTrue,
        );
      });
    });

    group('selection across getAllEmail reload:', () {
      final mailboxId = MailboxId(Id('inbox'));
      late RxList<PresentationEmail> displayedEmails;
      late Rx<SelectMode> dashboardSelectMode;
      late RxList<PresentationEmail> toolbarSelectedEmails;

      PresentationEmail makeEmail(String id, {bool selected = false}) => PresentationEmail(
        id: EmailId(Id(id)),
        mailboxIds: {mailboxId: true},
        selectMode: selected ? SelectMode.ACTIVE : SelectMode.INACTIVE,
      );

      void stubDashboard(List<PresentationEmail> shown) {
        displayedEmails = RxList(shown);
        dashboardSelectMode = Rx(SelectMode.ACTIVE);
        toolbarSelectedEmails = RxList();
        when(mockMailboxDashBoardController.emailsInCurrentMailbox).thenReturn(displayedEmails);
        when(mockMailboxDashBoardController.currentSelectMode).thenReturn(dashboardSelectMode);
        when(mockMailboxDashBoardController.listEmailSelected).thenReturn(toolbarSelectedEmails);
        when(mockMailboxDashBoardController.isSelectionEnabled()).thenReturn(true);
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.selectedMailbox).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.searchController).thenReturn(mockSearchController);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        when(mockMailboxDashBoardController.updateEmailList(any)).thenAnswer(
          (invocation) => displayedEmails.assignAll(
            invocation.positionalArguments.first as List<PresentationEmail>,
          ),
        );
      }

      tearDown(() {
        when(mockMailboxDashBoardController.isSelectionEnabled()).thenReturn(false);
        when(mockMailboxDashBoardController.currentSelectMode).thenReturn(Rx(SelectMode.INACTIVE));
        when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
      });

      test(
        'GIVEN an email is selected '
        'WHEN a getAllEmail reload returns it unselected '
        'THEN it SHOULD stay selected and the others unselected',
      () {
        stubDashboard([makeEmail('e0'), makeEmail('e1', selected: true)]);

        threadController.handleSuccessViewState(
          GetAllEmailSuccess(emailList: [makeEmail('e0'), makeEmail('e1')]),
        );

        expect(displayedEmails.map((email) => email.isSelected), [false, true]);
        expect(toolbarSelectedEmails.map((email) => email.id), [EmailId(Id('e1'))]);
        expect(dashboardSelectMode.value, SelectMode.ACTIVE);
      });

      test(
        'GIVEN an email is selected '
        'WHEN a getAllEmail reload no longer contains it '
        'THEN select mode SHOULD end with an empty selection',
      () {
        stubDashboard([makeEmail('e9', selected: true)]);

        threadController.handleSuccessViewState(
          GetAllEmailSuccess(emailList: [makeEmail('e0')]),
        );

        expect(dashboardSelectMode.value, SelectMode.INACTIVE);
        expect(toolbarSelectedEmails, isEmpty);
      });
    });

    group('canLoadMore after getAllEmail completes test:', () {
      final mailboxId = MailboxId(Id('inbox'));

      List<PresentationEmail> makeEmails(int count) => List.generate(
        count,
        (i) => PresentationEmail(
          id: EmailId(Id('e$i')),
          mailboxIds: {mailboxId: true},
        ),
      );

      void setupMocksForOnDone() {
        PlatformInfo.isTestingForWeb = false;
        when(mockMailboxDashBoardController.isEmailListDisplayed).thenReturn(false);
      }

      tearDown(() => PlatformInfo.isTestingForWeb = false);

      test(
        'GIVEN server returns fewer than limit emails '
        'WHEN getAllEmail stream completes (e.g. mailbox with 3 emails) '
        'THEN canLoadMore SHOULD be false — no Load More button',
      () {
        setupMocksForOnDone();
        final emails = makeEmails(3);
        threadController.viewState.value = Right(
          GetAllEmailSuccess(emailList: emails, currentMailboxId: mailboxId),
        );

        threadController.onDone();

        expect(threadController.canLoadMore, isFalse);
      });

      test(
        'GIVEN server returns exactly limit emails '
        'WHEN getAllEmail stream completes '
        'THEN canLoadMore SHOULD be true — more may exist',
      () {
        setupMocksForOnDone();
        final emails = makeEmails(ThreadConstants.maxCountEmails);
        threadController.viewState.value = Right(
          GetAllEmailSuccess(emailList: emails, currentMailboxId: mailboxId),
        );

        threadController.onDone();

        expect(threadController.canLoadMore, isTrue);
      });

      test(
        'GIVEN server returns an empty list '
        'WHEN getAllEmail stream completes (empty mailbox) '
        'THEN canLoadMore SHOULD be false',
      () {
        setupMocksForOnDone();
        threadController.viewState.value = Right(
          GetAllEmailSuccess(emailList: makeEmails(0), currentMailboxId: mailboxId),
        );

        threadController.onDone();

        expect(threadController.canLoadMore, isFalse);
      });

      test(
        'GIVEN getAllEmail fails and auto-load is not active '
        'WHEN the stream completes with GetAllEmailFailure '
        'THEN canLoadMore SHOULD be false',
      () {
        setupMocksForOnDone();
        threadController.canLoadMore = true;
        threadController.viewState.value =
            Left(GetAllEmailFailure(Exception('boom')));

        threadController.onDone();
        WidgetsBinding.instance
          ..handleBeginFrame(null)
          ..handleDrawFrame();

        expect(threadController.canLoadMore, isFalse);
      });
    });

    group('canLoadMore after loadMoreEmails completes test:', () {
      final mailboxId = MailboxId(Id('inbox'));

      List<PresentationEmail> makeEmails(int count) => List.generate(
        count,
        (i) => PresentationEmail(
          id: EmailId(Id('lm$i')),
          mailboxIds: {mailboxId: true},
        ),
      );

      void setupMocksForLoadMore() {
        PlatformInfo.isTestingForWeb = false;
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(mailboxId)));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
      }

      tearDown(() => PlatformInfo.isTestingForWeb = false);

      test(
        'GIVEN server returns fewer than limit emails in load-more response '
        'WHEN the last page has fewer items (e.g. 5 remaining) '
        'THEN canLoadMore SHOULD be false immediately — no extra empty request needed',
      () {
        setupMocksForLoadMore();
        final emails = makeEmails(5);

        threadController.handleSuccessViewState(LoadMoreEmailsSuccess(
          emails,
          serverEmailCount: emails.length,
        ));

        expect(threadController.canLoadMore, isFalse);
      });

      test(
        'GIVEN server returns exactly limit emails in load-more response '
        'WHEN more pages may exist '
        'THEN canLoadMore SHOULD be true',
      () {
        setupMocksForLoadMore();
        final emails = makeEmails(ThreadConstants.maxCountEmails);

        threadController.handleSuccessViewState(LoadMoreEmailsSuccess(
          emails,
          serverEmailCount: emails.length,
        ));

        expect(threadController.canLoadMore, isTrue);
      });

      test(
        'GIVEN server returns 0 emails in load-more response '
        'WHEN all emails have been loaded '
        'THEN canLoadMore SHOULD be false',
      () {
        setupMocksForLoadMore();

        threadController.handleSuccessViewState(LoadMoreEmailsSuccess(
          [],
          serverEmailCount: 0,
        ));

        expect(threadController.canLoadMore, isFalse);
      });

      test(
        'REGRESSION GIVEN a full server page whose anchor was stripped by the repo '
        '(arrives here as limit-1 = 19 all-new emails) '
        'WHEN more pages still exist on the server '
        'THEN canLoadMore SHOULD be true — a 19-item page must NOT be read as end-of-list',
      () {
        setupMocksForLoadMore();
        final emails = makeEmails(ThreadConstants.maxCountEmails - 1);

        threadController.handleSuccessViewState(LoadMoreEmailsSuccess(
          emails,
          serverEmailCount: ThreadConstants.maxCountEmails,
        ));

        expect(threadController.canLoadMore, isTrue);
      });

      test(
        'REGRESSION GIVEN a full server page contains no appendable email '
        'WHEN the pagination cursor cannot advance '
        'THEN load more SHOULD stop to prevent repeating the same JMAP request',
      () {
        setupMocksForLoadMore();
        final emails = makeEmails(ThreadConstants.maxCountEmails);
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList(emails));

        threadController.handleSuccessViewState(LoadMoreEmailsSuccess(
          emails,
          serverEmailCount: ThreadConstants.maxCountEmails,
        ));

        expect(threadController.canLoadMore, isFalse);
        expect(
          threadController.loadingMoreStatus.value,
          LoadingMoreStatus.completed,
        );
      });
    });

    group('canLoadMore lifecycle & guard regression:', () {
      tearDown(() {
        appProviderContainer
            .read(searchEmailPresentationProvider.notifier)
            .resetSearchMore();
      });

      test(
        'GIVEN canLoadMore was exhausted (false) '
        'WHEN resetToOriginalValue runs (e.g. switching mailbox) '
        'THEN canLoadMore SHOULD be re-enabled so the new mailbox can paginate',
      () {
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.listEmailSelected)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.currentSelectMode)
            .thenReturn(Rx(SelectMode.INACTIVE));
        threadController.canLoadMore = false;

        threadController.resetToOriginalValue();

        expect(threadController.canLoadMore, isTrue);
      });

      test(
        'GIVEN a load-more request failed '
        'WHEN handleFailureViewState receives LoadMoreEmailsFailure '
        'THEN canLoadMore SHOULD be true so the user can retry',
      () {
        threadController.canLoadMore = false;

        threadController.handleFailureViewState(
          LoadMoreEmailsFailure(Exception('network')),
        );

        expect(threadController.canLoadMore, isTrue);
      });

      test(
        'GIVEN canLoadMore is false and search is not active '
        'WHEN handleLoadMoreEmailsRequest is invoked '
        'THEN the load-more interactor SHOULD NOT be called — the guard blocks it',
      () {
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        threadController.canLoadMore = false;

        threadController.handleLoadMoreEmailsRequest();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      test(
        'GIVEN search is active '
        'WHEN handleLoadMoreEmailsRequest is invoked '
        'THEN it invokes search-more, NOT load-more (canLoadMore is not consulted)',
      () async {
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(true);
        appProviderContainer
            .read(searchEmailPresentationProvider.notifier)
            .setCanSearchMore(true);
        when(mockMailboxDashBoardController.sessionCurrent)
            .thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId)
            .thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.trashSpamMailboxIds)
            .thenReturn(null);
        final email = PresentationEmail(id: EmailId(Id('search-more-email')));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([email]));
        when(mockSearchMoreEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          position: anyNamed('position'),
          filter: anyNamed('filter'),
          properties: anyNamed('properties'),
          collapseThreads: anyNamed('collapseThreads'),
          lastEmailId: anyNamed('lastEmailId'),
        )).thenAnswer((_) => Stream.value(Right(SearchMoreEmailSuccess([]))));
        threadController.canLoadMore = false;

        threadController.handleLoadMoreEmailsRequest();

        await untilCalled(mockSearchMoreEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          position: anyNamed('position'),
          filter: anyNamed('filter'),
          properties: anyNamed('properties'),
          collapseThreads: anyNamed('collapseThreads'),
          lastEmailId: anyNamed('lastEmailId'),
        ));

        verify(mockSearchMoreEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          position: anyNamed('position'),
          filter: anyNamed('filter'),
          properties: anyNamed('properties'),
          collapseThreads: anyNamed('collapseThreads'),
          lastEmailId: anyNamed('lastEmailId'),
        )).called(1);
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      test(
        'REGRESSION GIVEN a mailbox load-more request is still running '
        'WHEN another scroll notification requests load more '
        'THEN only one request SHOULD be sent',
      () async {
        final pendingRequest = Completer<void>();
        final controllerUnderTest = ThreadController(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
        );
        addTearDown(controllerUnderTest.onClose);
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        when(mockMailboxDashBoardController.sessionCurrent)
            .thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId)
            .thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(MailboxId(Id('inbox')))));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.filterMessageOption)
            .thenReturn(Rx(FilterMessageOption.all));
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any))
            .thenAnswer((_) async* {
          await pendingRequest.future;
          yield Right(LoadMoreEmailsSuccess([], serverEmailCount: 0));
        });
        clearInteractions(mockLoadMoreEmailsInMailboxInteractor);

        controllerUnderTest.handleLoadMoreEmailsRequest();
        controllerUnderTest.handleLoadMoreEmailsRequest();

        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
        expect(
          controllerUnderTest.loadingMoreStatus.value,
          LoadingMoreStatus.running,
        );

        pendingRequest.complete();
        await pumpEventQueue();
      });
    });

    group('auto-load-more collapseThreads partial-page edge case test:', () {
      final mailboxId = MailboxId(Id('inbox'));

      List<PresentationEmail> makeEmails(int count) => List.generate(
        count,
        (i) => PresentationEmail(
          id: EmailId(Id('ct$i')),
          mailboxIds: {mailboxId: true},
        ),
      );

      ThreadController? collapseController;

      setUp(() => clearInteractions(mockLoadMoreEmailsInMailboxInteractor));

      ThreadController createController({required bool collapseThreads}) {
        return collapseController = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: collapseThreads,
        );
      }

      tearDown(() {
        PlatformInfo.isTestingForWeb = false;
        collapseController?.onClose();
        collapseController = null;
      });

      Future<void> completeGetAllEmailInShortViewport(
        WidgetTester tester,
        ThreadController controller, {
        required int emailCount,
      }) async {
        PlatformInfo.isTestingForWeb = false;

        final emails = makeEmails(emailCount);

        when(mockMailboxDashBoardController.isEmailListDisplayed).thenReturn(false);
        when(mockMailboxDashBoardController.sessionCurrent)
            .thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId)
            .thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(mailboxId)));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList(emails));
        when(mockMailboxDashBoardController.filterMessageOption)
            .thenReturn(Rx(FilterMessageOption.all));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any))
            .thenAnswer((_) => Stream.value(
              Right(LoadMoreEmailsSuccess([], serverEmailCount: 0)),
            ));

        // Mount an empty ListView so listEmailController.hasClients = true
        // and maxScrollExtent = 0 (content does not fill viewport).
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            height: 600,
            child: ListView(controller: controller.listEmailController),
          ),
        ));

        expect(controller.listEmailController.position.maxScrollExtent, 0.0);

        controller.viewState.value = Right(
          GetAllEmailSuccess(emailList: emails, currentMailboxId: mailboxId),
        );

        controller.onDone();
        await tester.pumpAndSettle();
      }

      testWidgets(
        'GIVEN collapseThreads returns a partial page (< maxCountEmails threads) '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN getAllEmail stream completes '
        'THEN auto-load-more SHOULD NOT be triggered — the server collapses '
        'before applying the limit, so the folder is exhausted',
      (tester) async {
        final controller = createController(collapseThreads: true);

        await completeGetAllEmailInShortViewport(
          tester,
          controller,
          emailCount: 15, // fewer than maxCountEmails = 20
        );

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(controller.canLoadMore, isFalse);
      });

      testWidgets(
        'GIVEN collapseThreads is disabled and getAllEmail returns a partial page '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN getAllEmail stream completes '
        'THEN auto-load-more SHOULD NOT be triggered — the mailbox is exhausted',
      (tester) async {
        final controller = createController(collapseThreads: false);

        await completeGetAllEmailInShortViewport(
          tester,
          controller,
          emailCount: 15, // fewer than maxCountEmails = 20
        );

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(controller.canLoadMore, isFalse);
      });

      testWidgets(
        'GIVEN collapseThreads is disabled and getAllEmail returns a full page '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN getAllEmail stream completes '
        'THEN auto-load-more IS triggered once — more emails may remain',
      (tester) async {
        final controller = createController(collapseThreads: false);

        await completeGetAllEmailInShortViewport(
          tester,
          controller,
          emailCount: ThreadConstants.maxCountEmails,
        );

        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
        expect(controller.canLoadMore, isFalse);
      });

      testWidgets(
        'GIVEN collapseThreads returns an empty page '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN getAllEmail stream completes '
        'THEN auto-load-more SHOULD NOT be triggered — the mailbox is empty',
      (tester) async {
        final controller = createController(collapseThreads: true);

        await completeGetAllEmailInShortViewport(
          tester,
          controller,
          emailCount: 0,
        );

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(controller.canLoadMore, isFalse);
      });

      test(
        'GIVEN collapseThreads returns a partial page (< maxCountEmails threads) '
        'AND canLoadMore is initially true before the call '
        'WHEN viewport is already full (_isAutoLoadMore = false) '
        'THEN canLoadMore SHOULD be false — no spurious Load More button',
      () {
        PlatformInfo.isTestingForWeb = false;
        // No scroll controller client → _isAutoLoadMore = false
        when(mockMailboxDashBoardController.isEmailListDisplayed).thenReturn(false);

        final partialEmails = makeEmails(15);
        threadController.canLoadMore = true;
        threadController.viewState.value = Right(
          GetAllEmailSuccess(emailList: partialEmails, currentMailboxId: mailboxId),
        );

        threadController.onDone();

        expect(threadController.canLoadMore, isFalse);
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });
    });

    group('collapseThreads on email-change refresh test:', () {
      final inboxMailbox = PresentationMailbox(MailboxId(Id('inbox')));
      final favoriteFolder = PresentationMailbox.favoriteFolder;

      // Earlier groups leave search results that onInit replays into the list.
      setUp(() {
        appProviderContainer.invalidate(searchExecutorServiceProvider);
        appProviderContainer.invalidate(searchEmailProvider);
        appProviderContainer.invalidate(searchEmailPresentationProvider);
        appProviderContainer.invalidate(searchViewStateProvider);
      });

      List<PresentationEmail> makeEmails(int count, MailboxId mailboxId) =>
          List.generate(
            count,
            (i) => PresentationEmail(
              id: EmailId(Id('rc$i')),
              mailboxIds: {mailboxId: true},
            ),
          );

      void stubDashboardForEmailStateChange(
        PresentationMailbox mailbox,
        List<PresentationEmail> emails,
        Rxn<EmailUIAction> emailAction,
      ) {
        when(mockMailboxDashBoardController.sessionCurrent)
            .thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId)
            .thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.currentEmailState)
            .thenReturn(jmap.State('old-state'));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(mailbox));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.emailUIAction).thenReturn(emailAction);
        when(mockMailboxDashBoardController.dashBoardAction).thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.viewState)
            .thenReturn(Rx(Right(UIState.idle)));
        when(mockMailboxDashBoardController.filterMessageOption)
            .thenReturn(Rx(FilterMessageOption.all));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.trashSpamMailboxIds).thenReturn(null);
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList(emails));
        when(mockMailboxDashBoardController.isEmailListDisplayed).thenReturn(false);
        when(mockMailboxDashBoardController.isSelectionEnabled()).thenReturn(false);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
      }

      void stubInteractorsForEmailStateChange(
        List<PresentationEmail> emails,
        MailboxId mailboxId,
      ) {
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => Stream.value(
              Right(RefreshChangesAllEmailSuccess(emailList: const [])),
            ));
        when(mockGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
          forceEmailQuery: anyNamed('forceEmailQuery'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => Stream.value(
              Right(GetAllEmailSuccess(emailList: emails, currentMailboxId: mailboxId)),
            ));
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any)).thenAnswer(
          (_) => Stream.value(Right(LoadMoreEmailsSuccess([], serverEmailCount: 0))),
        );
      }

      void verifyVirtualFolderQuery({required bool collapseThreads}) {
        verify(mockGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: false,
          forceEmailQuery: anyNamed('forceEmailQuery'),
          collapseThreads: collapseThreads,
        )).called(1);
      }

      Future<ThreadController> refreshAfterEmailStateChange(
        WidgetTester tester, {
        required bool collapseThreads,
        required PresentationMailbox mailbox,
      }) async {
        PlatformInfo.isTestingForWeb = false;
        clearInteractions(mockRefreshChangesEmailsInMailboxInteractor);
        clearInteractions(mockGetEmailsInMailboxInteractor);
        clearInteractions(mockLoadMoreEmailsInMailboxInteractor);

        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: collapseThreads,
        );
        addTearDown(() {
          controller.onClose();
          PlatformInfo.isTestingForWeb = false;
        });

        // Short viewport (maxScrollExtent = 0) so auto-load-more is allowed.
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(
            height: 600,
            child: ListView(controller: controller.listEmailController),
          ),
        ));

        final emails = makeEmails(3, mailbox.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(mailbox, emails, emailAction);
        stubInteractorsForEmailStateChange(emails, mailbox.id);

        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(
          newState: jmap.State('new-state'),
        );
        await tester.pumpAndSettle();
        return controller;
      }

      for (final collapseThreads in [true, false]) {
        testWidgets(
          'GIVEN collapseThreads is $collapseThreads and a regular mailbox is open '
          'WHEN the email state changes '
          'THEN the refresh query SHOULD use collapseThreads = $collapseThreads',
        (tester) async {
          await refreshAfterEmailStateChange(
            tester,
            collapseThreads: collapseThreads,
            mailbox: inboxMailbox,
          );

          verify(mockRefreshChangesEmailsInMailboxInteractor.execute(
            any,
            any,
            any,
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: collapseThreads,
          )).called(1);
        });
      }

      testWidgets(
        'WHEN a web inbox refresh is in flight\n'
        'AND a search starts before it answers\n'
        'THEN the refresh MUST NOT write inbox rows into the list',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;
        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: false,
        );
        addTearDown(() {
          controller.onClose();
          PlatformInfo.isTestingForWeb = false;
        });
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(
            height: 600,
            child: ListView(controller: controller.listEmailController),
          ),
        ));

        final inboxEmails = makeEmails(3, inboxMailbox.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(inboxMailbox, inboxEmails, emailAction);
        stubInteractorsForEmailStateChange(inboxEmails, inboxMailbox.id);

        var searchRunning = false;
        when(mockSearchController.isSearchEmailRunning)
            .thenAnswer((_) => searchRunning);

        final refresh = StreamController<Either<Failure, Success>>();
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => refresh.stream);

        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(
          newState: jmap.State('new-state'),
        );
        await tester.pump();
        expect(refresh.hasListener, isTrue);

        searchRunning = true;
        clearInteractions(mockMailboxDashBoardController);

        refresh.add(Right(RefreshChangesAllEmailSuccess(
          emailList: inboxEmails,
          currentMailboxId: inboxMailbox.id,
          currentEmailState: jmap.State('new-state'),
        )));
        await refresh.close();
        await tester.pumpAndSettle();

        verifyNever(mockMailboxDashBoardController.updateEmailList(any));
        verifyNever(mockMailboxDashBoardController.setCurrentEmailState(any));
      });

      testWidgets(
        'WHEN a folder load-more was deferred during a web inbox refresh\n'
        'AND a search starts before the refresh answers\n'
        'THEN releasing the hold MUST NOT load the next folder page\n'
        'AND MUST keep the search load-more status',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;
        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: true,
        );
        addTearDown(() {
          controller.onClose();
          PlatformInfo.isTestingForWeb = false;
        });
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(
            height: 600,
            child: ListView(controller: controller.listEmailController),
          ),
        ));

        final inboxEmails = makeEmails(3, inboxMailbox.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(inboxMailbox, inboxEmails, emailAction);
        stubInteractorsForEmailStateChange(inboxEmails, inboxMailbox.id);
        when(mockLoadMoreEmailsInMailboxInteractor.execute(any))
            .thenAnswer((_) => const Stream.empty());

        var searchRunning = false;
        when(mockSearchController.isSearchEmailRunning)
            .thenAnswer((_) => searchRunning);

        final refresh = StreamController<Either<Failure, Success>>();
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => refresh.stream);

        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(
          newState: jmap.State('new-state'),
        );
        await tester.pump();
        expect(refresh.hasListener, isTrue);

        controller.canLoadMore = true;
        clearInteractions(mockLoadMoreEmailsInMailboxInteractor);
        controller.handleLoadMoreEmailsRequest();
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));

        searchRunning = true;
        controller.loadingMoreStatus.value = LoadingMoreStatus.running;
        controller.canLoadMore = true;

        refresh.add(Right(RefreshChangesAllEmailSuccess(
          emailList: inboxEmails,
          currentMailboxId: inboxMailbox.id,
          currentEmailState: jmap.State('new-state'),
        )));
        await refresh.close();
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.running);

        searchRunning = false;
        controller.loadingMoreStatus.value = LoadingMoreStatus.idle;
        controller.canLoadMore = true;
        controller.handleLoadMoreEmailsRequest();
        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
      });

      testWidgets(
        'GIVEN collapseThreads is enabled and a virtual folder returns a partial page '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN the email state changes '
        'THEN the folder query SHOULD use collapseThreads = true '
        'AND auto-load-more SHOULD NOT be triggered — the folder is exhausted',
      (tester) async {
        await refreshAfterEmailStateChange(
          tester,
          collapseThreads: true,
          mailbox: favoriteFolder,
        );

        verifyVirtualFolderQuery(collapseThreads: true);
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      testWidgets(
        'GIVEN collapseThreads is disabled and a virtual folder returns a partial page '
        'AND the list content does not fill the viewport (maxScrollExtent = 0) '
        'WHEN the email state changes '
        'THEN the folder query SHOULD use collapseThreads = false '
        'AND auto-load-more SHOULD NOT be triggered — the folder is exhausted',
      (tester) async {
        final controller = await refreshAfterEmailStateChange(
          tester,
          collapseThreads: false,
          mailbox: favoriteFolder,
        );

        verifyVirtualFolderQuery(collapseThreads: false);
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(controller.canLoadMore, isFalse);
      });

      testWidgets('the email changes of an account shown before never reach the list once another one is shown',
          (tester) async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        PlatformInfo.isTestingForWeb = false;
        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: false,
        );
        addTearDown(controller.onClose);
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(height: 600, child: ListView(controller: controller.listEmailController)),
        ));
        final emails = makeEmails(3, inboxMailbox.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(inboxMailbox, emails, emailAction);
        stubInteractorsForEmailStateChange(emails, inboxMailbox.id);
        final bobChanges = StreamController<Either<Failure, Success>>();
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => bobChanges.stream);
        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pump();
        clearInteractions(mockMailboxDashBoardController);

        source.show(DelegationFixtures.carolAccountId);
        bobChanges.add(Right(RefreshChangesAllEmailSuccess(emailList: emails)));
        await bobChanges.close();
        await tester.pumpAndSettle();

        verifyNever(mockMailboxDashBoardController.updateEmailList(any));
      });

      testWidgets('an email change queued before an account switch is dropped once the switch cleared the email state',
          (tester) async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        PlatformInfo.isTestingForWeb = false;
        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: false,
        );
        addTearDown(controller.onClose);
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(height: 600, child: ListView(controller: controller.listEmailController)),
        ));
        final emails = makeEmails(3, inboxMailbox.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(inboxMailbox, emails, emailAction);
        stubInteractorsForEmailStateChange(emails, inboxMailbox.id);
        final bobChanges = StreamController<Either<Failure, Success>>();
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => bobChanges.stream);
        clearInteractions(mockRefreshChangesEmailsInMailboxInteractor);
        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pump();
        emailAction.value = RefreshChangeEmailAction(newState: jmap.State('newer-state'));
        await tester.pump();
        clearInteractions(mockAppToast);

        source.show(DelegationFixtures.carolAccountId);
        when(mockMailboxDashBoardController.currentEmailState).thenReturn(null);
        await bobChanges.close();
        await tester.pumpAndSettle();

        verify(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).called(1);
        verifyNever(mockAppToast.showToastErrorMessage(any, any));
      });

      for (final switched in [false, true]) {
        testWidgets('a failed email changes refresh ${switched ? 'of an account shown before is ignored' : 'clears the stale cache'}',
            (tester) async {
          ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
          final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
          PlatformInfo.isTestingForWeb = false;
          final controller = _ThreadControllerWithCollapseThreads(
            mockGetEmailsInMailboxInteractor,
            mockRefreshChangesEmailsInMailboxInteractor,
            mockLoadMoreEmailsInMailboxInteractor,
            mockGetEmailByIdInteractor,
            mockCleanAndGetEmailsInMailboxInteractor,
            collapseThreads: false,
          );
          addTearDown(controller.onClose);
          await tester.pumpWidget(GetMaterialApp(
            home: SizedBox(height: 600, child: ListView(controller: controller.listEmailController)),
          ));
          final emails = makeEmails(3, inboxMailbox.id);
          final emailAction = Rxn<EmailUIAction>();
          stubDashboardForEmailStateChange(inboxMailbox, emails, emailAction);
          stubInteractorsForEmailStateChange(emails, inboxMailbox.id);
          final bobChanges = StreamController<Either<Failure, Success>>();
          when(mockRefreshChangesEmailsInMailboxInteractor.execute(
            any,
            any,
            any,
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: anyNamed('collapseThreads'),
          )).thenAnswer((_) => bobChanges.stream);
          controller.onInit();
          emailAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
          await tester.pump();
          clearInteractions(mockCachingManager);

          if (switched) source.show(DelegationFixtures.carolAccountId);
          bobChanges.addError(CannotCalculateChangesMethodResponseException());
          await bobChanges.close();
          await tester.pumpAndSettle();

          if (switched) {
            verifyNever(mockCachingManager.clearAllEmailAndStateCache());
          } else {
            verify(mockCachingManager.clearAllEmailAndStateCache()).called(1);
          }
        });
      }

      testWidgets('the virtual folder emails of an account shown before never reach the list once another one is shown',
          (tester) async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
        final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
        PlatformInfo.isTestingForWeb = false;
        final controller = _ThreadControllerWithCollapseThreads(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
          collapseThreads: false,
        );
        addTearDown(controller.onClose);
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(height: 600, child: ListView(controller: controller.listEmailController)),
        ));
        final emails = makeEmails(3, favoriteFolder.id);
        final emailAction = Rxn<EmailUIAction>();
        stubDashboardForEmailStateChange(favoriteFolder, emails, emailAction);
        stubInteractorsForEmailStateChange(emails, favoriteFolder.id);
        final bobFolderEmails = StreamController<Either<Failure, Success>>();
        when(mockGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: false,
          forceEmailQuery: anyNamed('forceEmailQuery'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => bobFolderEmails.stream);
        addTearDown(() => stubInteractorsForEmailStateChange(emails, favoriteFolder.id));
        controller.onInit();
        emailAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pump();
        clearInteractions(mockMailboxDashBoardController);

        source.show(DelegationFixtures.carolAccountId);
        final bobFolderSuccess = GetAllEmailSuccess(emailList: emails, currentMailboxId: favoriteFolder.id);
        bobFolderEmails.add(Right(bobFolderSuccess));
        await bobFolderEmails.close();
        await tester.pumpAndSettle();

        expect(controller.viewState.value.getOrElse(() => UIState.idle), isNot(same(bobFolderSuccess)));
      });
    });

    group('SearchLayoutCoordinator test:', () {
      final searchEmails = List.generate(
        30,
        (index) => PresentationEmail(id: EmailId(Id('search-$index'))),
      );
      final dispatchContext = SearchDispatchContext(
        session: SessionFixtures.aliceSession,
        accountId: AccountFixtures.aliceAccountId,
        properties: Properties({'id'}),
        collapseThreads: false,
        trashSpamMailboxIds: null,
      );

      setUp(() {
        reset(mockResponsiveUtils);
        reset(mockSearchController);
        reset(mockMailboxDashBoardController);
        reset(mockSearchEmailInteractor);
        appProviderContainer.invalidate(searchExecutorServiceProvider);
        appProviderContainer.invalidate(searchEmailProvider);
        appProviderContainer.invalidate(searchEmailPresentationProvider);
        appProviderContainer.invalidate(searchViewStateProvider);
      });

      tearDown(() async {
        if (Get.isRegistered<SearchEmailController>()) {
          await Get.delete<SearchEmailController>(force: true);
        }
        if (Get.isRegistered<QuickSearchEmailInteractor>()) {
          await Get.delete<QuickSearchEmailInteractor>(force: true);
        }
        if (Get.isRegistered<SaveRecentSearchInteractor>()) {
          await Get.delete<SaveRecentSearchInteractor>(force: true);
        }
        if (Get.isRegistered<GetAllRecentSearchLatestInteractor>()) {
          await Get.delete<GetAllRecentSearchLatestInteractor>(force: true);
        }
        appProviderContainer.invalidate(searchExecutorServiceProvider);
        appProviderContainer.invalidate(searchEmailProvider);
        appProviderContainer.invalidate(searchEmailPresentationProvider);
        appProviderContainer.invalidate(searchViewStateProvider);
        PlatformInfo.isTestingForWeb = false;
        reset(mockResponsiveUtils);
        reset(mockSearchController);
        reset(mockMailboxDashBoardController);
        reset(mockSearchEmailInteractor);
      });

      void stubSearchExecution() {
        when(mockSearchEmailInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          position: anyNamed('position'),
          sort: anyNamed('sort'),
          filter: anyNamed('filter'),
          collapseThreads: anyNamed('collapseThreads'),
          properties: anyNamed('properties'),
          needRefreshSearchState: anyNamed('needRefreshSearchState'),
        )).thenAnswer(
          (_) => Stream.value(Right(SearchEmailSuccess(searchEmails))),
        );
      }

      void stubActiveSearchWithOpenEmail() {
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(true);
        when(mockMailboxDashBoardController.isEmailOpened).thenReturn(true);
      }

      testWidgets(
        'active search handed to desktop replays the SSOT into the thread list',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          PlatformInfo.isTestingForWeb = false;
          final displayedEmails = <PresentationEmail>[].obs;
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(displayedEmails);
          when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(null));
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.isSelectionEnabled())
              .thenReturn(false);
          when(mockMailboxDashBoardController.updateEmailList(any)).thenAnswer(
            (invocation) => displayedEmails.assignAll(
              invocation.positionalArguments.first
                  as List<PresentationEmail>,
            ),
          );
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          when(mockSearchController.searchQuery).thenReturn(null);
          stubSearchExecution();
          final service =
              appProviderContainer.read(searchExecutorServiceProvider);
          final controllerUnderTest =
              createThreadControllerForSearchLayoutTest();
          final observer = ThreadSearchExecutionObserver(controllerUnderTest);
          service.register(observer);
          addTearDown(() => service.unregister(observer));
          await service.dispatch(const NewSearchIntent(), dispatchContext);
          await tester.pump();
          expect(displayedEmails, hasLength(searchEmails.length));
          displayedEmails.clear();
          clearInteractions(mockMailboxDashBoardController);

          controllerUnderTest.searchLayoutCoordinator.reconcile(true);

          expect(displayedEmails, hasLength(searchEmails.length));
          verify(
            mockMailboxDashBoardController.dispatchRoute(
              DashboardRoutes.thread,
            ),
          ).called(1);
        },
      );

      testWidgets(
        'active search handed to mobile creates its binding and hydrates it',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          // Reset so web-only navigation-route generation (Uri.base.origin,
          // which throws on the VM test host's file:// scheme) is skipped.
          PlatformInfo.isTestingForWeb = false;
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(false);
          when(mockMailboxDashBoardController.dashBoardAction)
              .thenReturn(Rxn(null));
          when(mockMailboxDashBoardController.viewState)
              .thenReturn(Rx(Right(UIState.idle)));
          when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.accountId).thenReturn(Rxn(null));
          when(mockMailboxDashBoardController.sessionCurrent).thenReturn(null);
          when(mockMailboxDashBoardController.currentSortOrder)
              .thenReturn(EmailSortOrderType.mostRecent);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          const desktopSearchText = 'responsive search';
          appProviderContainer.read(searchFilterProvider.notifier).set(
            SearchEmailFilter(text: SearchQuery(desktopSearchText)),
          );
          Get.put<QuickSearchEmailInteractor>(
            _MockQuickSearchEmailInteractor(),
          );
          Get.put<SaveRecentSearchInteractor>(
            _MockSaveRecentSearchInteractor(),
          );
          Get.put<GetAllRecentSearchLatestInteractor>(
            _MockGetAllRecentSearchLatestInteractor(),
          );
          stubSearchExecution();
          final service =
              appProviderContainer.read(searchExecutorServiceProvider);
          final observer = _NoOpSearchObserver();
          service.register(observer);
          addTearDown(() => service.unregister(observer));
          await service.dispatch(const NewSearchIntent(), dispatchContext);
          await tester.pump();

          createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator
              .reconcile(false);
          await tester.pump();

          expect(Get.isRegistered<SearchEmailController>(), isTrue);
          expect(
            appProviderContainer
                .read(searchEmailPresentationProvider)
                .listResultSearch,
            hasLength(searchEmails.length),
          );
          expect(
            appProviderContainer
                .read(searchEmailPresentationProvider)
                .searchIsRunning,
            isTrue,
          );
          expect(
            Get.find<SearchEmailController>()
                .textInputSearchController
                .text,
            desktopSearchText,
          );
          expect(
            appProviderContainer
                .read(searchEmailPresentationProvider)
                .currentSearchText,
            desktopSearchText,
          );
          verify(mockSearchController.activateSimpleSearch()).called(1);
          verify(
            mockMailboxDashBoardController.dispatchRoute(
              DashboardRoutes.searchEmail,
            ),
          ).called(1);
        },
      );

      test(
        'REGRESSION active search handed to desktop keeps an open email detail',
      () {
        stubActiveSearchWithOpenEmail();

        createThreadControllerForSearchLayoutTest()
            .searchLayoutCoordinator
            .reconcile(true);

        verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
      });

      test(
        'REGRESSION active search handed to mobile keeps an open email detail',
      () {
        stubActiveSearchWithOpenEmail();

        createThreadControllerForSearchLayoutTest(
          mobileOwnerRegistry: _TestSearchEmailLayoutOwnerRegistry(),
        ).searchLayoutCoordinator.reconcile(false);

        verify(mockSearchController.activateSimpleSearch()).called(1);
        verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
      });

      test(
        'REGRESSION mobile handoff keeps desktop presentation ownership '
        'so closing search on mobile restores the mailbox list',
      () {
        stubActiveSearchWithOpenEmail();
        final coordinator = createThreadControllerForSearchLayoutTest(
          mobileOwnerRegistry: _TestSearchEmailLayoutOwnerRegistry(),
        ).searchLayoutCoordinator;

        coordinator.markDesktopSearchPresentation();
        coordinator.reconcile(false);

        expect(coordinator.takeDesktopSearchPresentation(), isTrue);
      });

      test('mobile handoff without desktop presentation leaves ownership unset',
      () {
        stubActiveSearchWithOpenEmail();
        final coordinator = createThreadControllerForSearchLayoutTest(
          mobileOwnerRegistry: _TestSearchEmailLayoutOwnerRegistry(),
        ).searchLayoutCoordinator;

        coordinator.reconcile(false);

        expect(coordinator.takeDesktopSearchPresentation(), isFalse);
      });

      test('desktop handoff records desktop presentation ownership', () {
        stubActiveSearchWithOpenEmail();
        final coordinator = createThreadControllerForSearchLayoutTest()
            .searchLayoutCoordinator;

        coordinator.reconcile(true);

        expect(coordinator.takeDesktopSearchPresentation(), isTrue);
      });

      test('no active search is a no-op', () {
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        createThreadControllerForSearchLayoutTest()
            .searchLayoutCoordinator
            .reconcile(true);

        verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
      });

      testWidgets(
        'a resize inside the same breakpoint does not redo the handoff',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          when(mockResponsiveUtils.isMatchedDesktopWidth(any)).thenAnswer(
            (invocation) =>
                (invocation.positionalArguments.first as double) >= 1200,
          );
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.isEmailOpened)
              .thenReturn(false);
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);
          final coordinator = createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator;

          coordinator.handleBrowserWidthChange(1400);
          await tester.pump();
          coordinator.handleBrowserWidthChange(1100);
          await tester.pump();
          coordinator.handleBrowserWidthChange(1400);
          await tester.pump();

          clearInteractions(mockMailboxDashBoardController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          coordinator.handleBrowserWidthChange(1400);
          await tester.pump();

          verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
        },
      );

      testWidgets(
        'failed mobile handoff retries after the owner becomes available',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          when(mockResponsiveUtils.isMatchedDesktopWidth(any)).thenAnswer(
            (invocation) =>
                (invocation.positionalArguments.first as double) >= 1200,
          );
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.isEmailOpened)
              .thenReturn(false);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          final ownerRegistry =
              _ConfigurableSearchEmailLayoutOwnerRegistry();
          final coordinator = createThreadControllerForSearchLayoutTest(
            mobileOwnerRegistry: ownerRegistry,
          ).searchLayoutCoordinator;

          coordinator.handleBrowserWidthChange(1200);
          await tester.pump();
          coordinator.handleBrowserWidthChange(900);
          await tester.pump();

          verifyNever(mockSearchController.activateSimpleSearch());
          verifyNever(mockMailboxDashBoardController.dispatchRoute(any));

          ownerRegistry.canPrepare = true;
          clearInteractions(mockSearchController);
          clearInteractions(mockMailboxDashBoardController);
          coordinator.handleBrowserWidthChange(900);
          await tester.pump();

          verify(mockSearchController.activateSimpleSearch()).called(1);
          verify(
            mockMailboxDashBoardController.dispatchRoute(
              DashboardRoutes.searchEmail,
            ),
          ).called(1);
        },
      );

      testWidgets(
        'breakpoint crossing reconciles only after the next frame',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          when(mockResponsiveUtils.isMatchedDesktopWidth(any)).thenAnswer(
            (invocation) =>
                (invocation.positionalArguments.first as double) >= 1200,
          );
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(RxList([]));
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);
          final coordinator = createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator;
          coordinator.handleBrowserWidthChange(900);
          await tester.pump();
          clearInteractions(mockMailboxDashBoardController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          coordinator.handleBrowserWidthChange(1200);

          verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
          await tester.pump();
          verify(
            mockMailboxDashBoardController.dispatchRoute(
              DashboardRoutes.thread,
            ),
          ).called(1);
        },
      );

      testWidgets(
        'crossing back before the frame drops the stale handoff',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          when(mockResponsiveUtils.isMatchedDesktopWidth(any)).thenAnswer(
            (invocation) =>
                (invocation.positionalArguments.first as double) >= 1200,
          );
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);
          final coordinator = createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator;
          coordinator.handleBrowserWidthChange(1200);
          await tester.pump();
          clearInteractions(mockMailboxDashBoardController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          coordinator.handleBrowserWidthChange(900);
          coordinator.handleBrowserWidthChange(1200);
          await tester.pump();

          verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
        },
      );

      testWidgets(
        'separate breakpoint crossings are reconciled independently',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          when(mockResponsiveUtils.isMatchedDesktopWidth(any)).thenAnswer(
            (invocation) =>
                (invocation.positionalArguments.first as double) >= 1200,
          );
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(RxList([]));
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);
          final coordinator = createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator;
          coordinator.handleBrowserWidthChange(900);
          await tester.pump();
          clearInteractions(mockMailboxDashBoardController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          coordinator.handleBrowserWidthChange(1200);
          await tester.pump();
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);
          coordinator.handleBrowserWidthChange(900);
          await tester.pump();
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          coordinator.handleBrowserWidthChange(1200);
          await tester.pump();

          verify(
            mockMailboxDashBoardController.dispatchRoute(
              DashboardRoutes.thread,
            ),
          ).called(2);
        },
      );
    });

    group('restore mailbox list after responsive search handoff:', () {
      testWidgets(
        'desktop search ownership is replaced with the selected mailbox list',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          await tester.pumpWidget(
            const GetMaterialApp(home: SizedBox.shrink()),
          );
          PlatformInfo.isTestingForWeb = false;
          final controllerUnderTest = ThreadController(
            mockGetEmailsInMailboxInteractor,
            mockRefreshChangesEmailsInMailboxInteractor,
            mockLoadMoreEmailsInMailboxInteractor,
            mockGetEmailByIdInteractor,
            mockCleanAndGetEmailsInMailboxInteractor,
          );
          addTearDown(() {
            PlatformInfo.isTestingForWeb = false;
            controllerUnderTest.onClose();
          });
          final mailboxId = MailboxId(Id('inbox'));
          final mailbox = PresentationMailbox(
            mailboxId,
            role: PresentationMailbox.roleInbox,
          );
          final searchEmail = PresentationEmail(
            id: EmailId(Id('search-email')),
          );
          final mailboxEmail = PresentationEmail(
            id: EmailId(Id('mailbox-email')),
            mailboxIds: {mailboxId: true},
          );
          final displayedEmails = <PresentationEmail>[searchEmail].obs;
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(displayedEmails);
          when(mockMailboxDashBoardController.listEmailSelected)
              .thenReturn(RxList([]));
          when(mockMailboxDashBoardController.currentSelectMode)
              .thenReturn(Rx(SelectMode.INACTIVE));
          when(mockMailboxDashBoardController.accountId)
              .thenReturn(Rxn(AccountFixtures.aliceAccountId));
          when(mockMailboxDashBoardController.sessionCurrent)
              .thenReturn(SessionFixtures.aliceSession);
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(mailbox));
          when(mockMailboxDashBoardController.filterMessageOption)
              .thenReturn(Rx(FilterMessageOption.all));
          when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
          when(mockMailboxDashBoardController.isSelectionEnabled())
              .thenReturn(false);
          when(mockMailboxDashBoardController.updateEmailList(any)).thenAnswer(
            (invocation) => displayedEmails.assignAll(
              invocation.positionalArguments.first as List<PresentationEmail>,
            ),
          );
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          when(mockSearchController.searchQuery).thenReturn(null);
          when(mockGetEmailsInMailboxInteractor.execute(
            any,
            any,
            limit: anyNamed('limit'),
            sort: anyNamed('sort'),
            emailFilter: anyNamed('emailFilter'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            getLatestChanges: anyNamed('getLatestChanges'),
            useCache: anyNamed('useCache'),
            forceEmailQuery: anyNamed('forceEmailQuery'),
            collapseThreads: anyNamed('collapseThreads'),
          )).thenAnswer(
            (_) => Stream.value(Right(GetAllEmailSuccess(
              emailList: [mailboxEmail],
              currentMailboxId: mailboxId,
            ))),
          );
          clearInteractions(mockGetEmailsInMailboxInteractor);

          ThreadSearchExecutionObserver(controllerUnderTest)
              .onNewSearchStarted();
          expect(displayedEmails, isEmpty);
          when(mockSearchController.isSearchEmailRunning).thenReturn(false);

          controllerUnderTest.restoreMailboxEmailListAfterSearch();
          await tester.pump();

          expect(displayedEmails, [mailboxEmail]);
          verify(mockGetEmailsInMailboxInteractor.execute(
            any,
            any,
            limit: anyNamed('limit'),
            sort: anyNamed('sort'),
            emailFilter: anyNamed('emailFilter'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            getLatestChanges: false,
            useCache: anyNamed('useCache'),
            forceEmailQuery: anyNamed('forceEmailQuery'),
            collapseThreads: anyNamed('collapseThreads'),
          )).called(1);

          final nextPage = List.generate(
            ThreadConstants.maxCountEmails,
            (index) => PresentationEmail(
              id: EmailId(Id('mailbox-more-$index')),
              mailboxIds: {mailboxId: true},
            ),
          );
          PlatformInfo.isTestingForWeb = false;
          controllerUnderTest.handleSuccessViewState(
            LoadMoreEmailsSuccess(
              nextPage,
              serverEmailCount: ThreadConstants.maxCountEmails,
            ),
          );

          expect(controllerUnderTest.canLoadMore, isTrue);
          expect(
            displayedEmails,
            containsAll(nextPage),
          );
        },
      );

      test('mobile-only search does not reload the mailbox list', () {
        final controllerUnderTest = ThreadController(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
        );
        addTearDown(controllerUnderTest.onClose);
        clearInteractions(mockGetEmailsInMailboxInteractor);

        controllerUnderTest.restoreMailboxEmailListAfterSearch();

        verifyNever(mockGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: anyNamed('limit'),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
          forceEmailQuery: anyNamed('forceEmailQuery'),
          collapseThreads: anyNamed('collapseThreads'),
        ));
      });

      test(
        'mobile handoff skips routing when SearchEmailController cannot be resolved',
        () {
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);

          final coordinator = createThreadControllerForSearchLayoutTest()
              .searchLayoutCoordinator;

          expect(
            () => coordinator.reconcile(false),
            returnsNormally,
          );
          verifyNever(mockMailboxDashBoardController.dispatchRoute(any));
        },
      );
    });

    group('ThreadSearchExecutionObserver ownership guard test:', () {
      final mailboxId = MailboxId(Id('inbox'));
      late ThreadSearchExecutionObserver observer;

      setUp(() {
        observer = ThreadSearchExecutionObserver(threadController);
        clearInteractions(mockMailboxDashBoardController);
      });

      tearDown(() => reset(mockResponsiveUtils));

      for (final keepsOwnership in [true, false]) {
        testWidgets(
          'GIVEN desktop owns a search result that can load more on a short list '
          'WHEN ${keepsOwnership ? 'the list is laid out' : 'mobile takes the results over before the list is laid out'} '
          'THEN the thread ${keepsOwnership ? 'SHOULD' : 'SHOULD NOT'} search more',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() {
            PlatformInfo.isTestingForWeb = false;
            appProviderContainer
                .read(searchEmailPresentationProvider.notifier)
                .setCanSearchMore(false);
          });
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(PresentationMailbox(mailboxId)));
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(RxList([PresentationEmail(id: EmailId(Id('found')))]));
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          await tester.pumpWidget(GetMaterialApp(
            home: SizedBox(
              height: 600,
              child: ListView(controller: threadController.listEmailController),
            ),
          ));

          observer.onSearchResult(
            const SearchEmailResult(emails: [], canLoadMore: true),
            isFreshResult: false,
          );
          if (!keepsOwnership) {
            when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(false);
          }
          clearInteractions(mockMailboxDashBoardController);
          await tester.pump();

          // Search-more builds its dispatch context from the session, and stops
          // there as the test session is null.
          if (keepsOwnership) {
            verify(mockMailboxDashBoardController.sessionCurrent).called(1);
          } else {
            verifyNever(mockMailboxDashBoardController.sessionCurrent);
          }
        });
      }

      for (final keepsOwnership in [true, false]) {
        testWidgets(
          'GIVEN desktop shows a search result that can load more on a short list '
          'WHEN the browser is resized ${keepsOwnership ? 'within the desktop layout' : 'into the mobile layout'} '
          'THEN the thread ${keepsOwnership ? 'SHOULD' : 'SHOULD NOT'} search more',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() {
            PlatformInfo.isTestingForWeb = false;
            appProviderContainer
                .read(searchEmailPresentationProvider.notifier)
                .setCanSearchMore(false);
          });
          when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(keepsOwnership);
          when(mockMailboxDashBoardController.selectedMailbox)
              .thenReturn(Rxn(PresentationMailbox(mailboxId)));
          when(mockMailboxDashBoardController.emailsInCurrentMailbox)
              .thenReturn(RxList([PresentationEmail(id: EmailId(Id('found')))]));
          when(mockMailboxDashBoardController.searchController)
              .thenReturn(mockSearchController);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          appProviderContainer
              .read(searchEmailPresentationProvider.notifier)
              .setCanSearchMore(true);
          await tester.pumpWidget(GetMaterialApp(
            home: SizedBox(
              height: 600,
              child: ListView(controller: threadController.listEmailController),
            ),
          ));
          clearInteractions(mockMailboxDashBoardController);

          threadController.handleBrowserResize();
          await tester.pump();

          // Search-more builds its dispatch context from the session, and stops
          // there as the test session is null.
          if (keepsOwnership) {
            verify(mockMailboxDashBoardController.sessionCurrent).called(1);
          } else {
            verifyNever(mockMailboxDashBoardController.sessionCurrent);
          }
        });
      }

      testWidgets(
        'GIVEN desktop owns a search result that can load more '
        'WHEN the laid-out list already scrolls '
        'THEN the thread SHOULD NOT search more',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() {
          PlatformInfo.isTestingForWeb = false;
          appProviderContainer
              .read(searchEmailPresentationProvider.notifier)
              .setCanSearchMore(false);
        });
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(mailboxId)));
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([PresentationEmail(id: EmailId(Id('found')))]));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockSearchController.isSearchEmailRunning).thenReturn(true);
        await tester.pumpWidget(GetMaterialApp(
          home: SizedBox(
            height: 600,
            child: ListView(
              controller: threadController.listEmailController,
              children: const [SizedBox(height: 1200)],
            ),
          ),
        ));
        clearInteractions(mockMailboxDashBoardController);

        observer.onSearchResult(
          const SearchEmailResult(emails: [], canLoadMore: true),
          isFreshResult: false,
        );
        await tester.pump();

        // Search-more would build its dispatch context from the session.
        verifyNever(mockMailboxDashBoardController.sessionCurrent);
      });

      testWidgets(
        'GIVEN the layout is not web desktop (small screen) '
        'WHEN a search result is dispatched by the executor '
        'THEN the thread SHOULD ignore it — no mutation of the off-screen list',
      (tester) async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(false);

        observer.onSearchResult(
          const SearchEmailResult(emails: [], canLoadMore: false),
          isFreshResult: true,
        );

        verifyNever(mockMailboxDashBoardController.updateEmailList(any));
        verifyNever(
          mockMailboxDashBoardController.updateRefreshAllEmailState(any),
        );
      });

      testWidgets(
        'GIVEN desktop owns a replayed search failure '
        'THEN it hydrates failure state without repeating the toast',
      (tester) async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        clearInteractions(mockAppToast);

        observer.onSearchFailure(
          Exception('search failed'),
          isReplay: true,
        );

        verify(
          mockMailboxDashBoardController.updateRefreshAllEmailState(any),
        ).called(1);
        verifyNever(mockAppToast.showToastMessageWithMultipleActions(
          any,
          any,
          actions: anyNamed('actions'),
          textColor: anyNamed('textColor'),
          backgroundColor: anyNamed('backgroundColor'),
          infinityToast: anyNamed('infinityToast'),
        ));
      });

      testWidgets(
        'GIVEN the layout is not web desktop (small screen) '
        'WHEN a search failure is dispatched by the executor '
        'THEN the thread SHOULD ignore it — no duplicate failure state/toast',
      (tester) async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(false);

        observer.onSearchFailure(Exception('search failed'));

        verifyNever(
          mockMailboxDashBoardController.updateRefreshAllEmailState(any),
        );
      });

      testWidgets(
        'GIVEN the layout IS web desktop (inline search, incl. threadDetailed) '
        'WHEN a search result is dispatched by the executor '
        'THEN the thread SHOULD apply it to the mailbox list',
      (tester) async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(mailboxId)));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.isSelectionEnabled())
            .thenReturn(false);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        observer.onSearchResult(
          const SearchEmailResult(emails: [], canLoadMore: false),
          isFreshResult: true,
        );

        verify(mockMailboxDashBoardController.updateEmailList(any)).called(1);
      });

      testWidgets(
        'GIVEN the layout IS web desktop and a search is loading '
        'WHEN the executor delivers the result '
        'THEN viewState SHOULD leave SearchingState so the loading bar stops',
      (tester) async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        when(mockResponsiveUtils.isWebDesktop(any)).thenReturn(true);
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList([]));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(PresentationMailbox(mailboxId)));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.isSelectionEnabled())
            .thenReturn(false);
        when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);

        observer.onSearchLoading();
        expect(
          threadController.viewState.value.getOrElse(() => UIState.idle),
          isA<SearchingState>(),
        );

        observer.onSearchResult(
          const SearchEmailResult(emails: [], canLoadMore: false),
          isFreshResult: true,
        );

        expect(
          threadController.viewState.value.getOrElse(() => UIState.idle),
          isA<SearchEmailSuccess>(),
        );
      });
    });

    group('shouldAutoLoadMoreByEstimatedHeight unit test:', () {
      test(
        'GIVEN totalHeight is 0 (empty list) '
        'WHEN no emails are loaded '
        'THEN SHOULD return false — nothing to trigger load from',
      () {
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(0, 816),
          isFalse,
        );
      });

      test(
        'GIVEN totalHeight is less than viewportHeight '
        'WHEN content does not fill the viewport '
        'THEN SHOULD return true',
      () {
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(800, 816),
          isTrue,
        );
      });

      test(
        'GIVEN totalHeight equals viewportHeight '
        'WHEN estimated height exactly fills the viewport '
        'THEN SHOULD return false — actual rendered height likely already overflows',
      () {
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(816, 816),
          isFalse,
        );
      });

      test(
        'GIVEN totalHeight exceeds viewportHeight '
        'WHEN content overflows the viewport '
        'THEN SHOULD return false',
      () {
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(1200, 816),
          isFalse,
        );
      });

      test(
        'GIVEN 20 emails × 40px estimate = 800px with viewport 816px '
        'WHEN actual rendered height is likely larger (e.g. 70px/email = 1400px) '
        'THEN SHOULD return true — one extra load may occur but no infinite loop',
      () {
        const estimatedHeight =
            20 * ThreadConstants.defaultMaxHeightEmailItemOnBrowser;
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(estimatedHeight, 816),
          isTrue,
        );
      });

      test(
        'GIVEN 21 emails × 40px estimate = 840px with viewport 816px '
        'WHEN estimated height exceeds viewport on large-screen browser '
        'THEN SHOULD return false to prevent infinite load-more loop',
      () {
        const estimatedHeight =
            21 * ThreadConstants.defaultMaxHeightEmailItemOnBrowser;
        expect(
          AutoLoadMorePolicy.shouldAutoLoadMoreByEstimatedHeight(estimatedHeight, 816),
          isFalse,
        );
      });
    });

    group('handleErrorViewState defensive fallback::test', () {
      test(
        'GIVEN an unknown error broke the state stream while loading '
        'WHEN handleErrorViewState is called with an unhandled error '
        'THEN SHOULD clear the loading state back to idle so the list is not stuck',
      () {
        // Arrange: list is currently showing a loading state.
        threadController.dispatchState(Right(LoadingState()));

        // Act: an interactor forwarded an unexpected error instead of a Left failure.
        threadController.handleErrorViewState(Exception('boom'), StackTrace.empty);

        // Assert: state cleared back to idle (loading spinner removed).
        final state = threadController.viewState.value;
        expect(state.isRight(), isTrue);
        expect(state.getOrElse(() => LoadingState()), UIState.idle);
      });
    });

    group('websocket email refresh:', () {
      late Rxn<EmailUIAction> emailAction;
      late ThreadController refreshController;

      void stubDashboardForRefresh() {
        emailAction = Rxn<EmailUIAction>();
        when(mockMailboxDashBoardController.sessionCurrent)
            .thenReturn(SessionFixtures.aliceSession);
        when(mockMailboxDashBoardController.accountId)
            .thenReturn(Rxn(AccountFixtures.aliceAccountId));
        when(mockMailboxDashBoardController.currentEmailState)
            .thenReturn(jmap.State('old-state'));
        when(mockMailboxDashBoardController.selectedMailbox)
            .thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.searchController)
            .thenReturn(mockSearchController);
        when(mockMailboxDashBoardController.emailUIAction)
            .thenReturn(emailAction);
        when(mockMailboxDashBoardController.dashBoardAction)
            .thenReturn(Rxn(null));
        when(mockMailboxDashBoardController.viewState)
            .thenReturn(Rx(Right(UIState.idle)));
        when(mockMailboxDashBoardController.filterMessageOption)
            .thenReturn(Rx(FilterMessageOption.all));
        when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
        when(mockMailboxDashBoardController.trashSpamMailboxIds)
            .thenReturn(null);
        when(mockMailboxDashBoardController.emailsInCurrentMailbox)
            .thenReturn(RxList<PresentationEmail>());
        when(mockMailboxDashBoardController.currentSelectMode)
            .thenReturn(Rx(SelectMode.INACTIVE));
        when(mockMailboxDashBoardController.listEmailSelected)
            .thenReturn(RxList([]));
        when(mockSearchController.isSearchEmailRunning).thenReturn(false);
      }

      void stubRefreshAnswers(
        List<Either<Failure, Success>> Function(int call) answerFor,
      ) {
        var call = 0;
        when(mockRefreshChangesEmailsInMailboxInteractor.execute(
          any,
          any,
          any,
          sort: anyNamed('sort'),
          limit: anyNamed('limit'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          emailFilter: anyNamed('emailFilter'),
          collapseThreads: anyNamed('collapseThreads'),
        )).thenAnswer((_) => Stream.fromIterable(answerFor(++call)));
      }

      VerificationResult verifyRefreshExecuted() =>
          verify(mockRefreshChangesEmailsInMailboxInteractor.execute(
            any,
            any,
            any,
            sort: anyNamed('sort'),
            limit: anyNamed('limit'),
            propertiesCreated: anyNamed('propertiesCreated'),
            propertiesUpdated: anyNamed('propertiesUpdated'),
            emailFilter: anyNamed('emailFilter'),
            collapseThreads: anyNamed('collapseThreads'),
          ));

      Future<void> pushEmailState(WidgetTester tester) async {
        refreshController.onInit();
        emailAction.value =
            RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
      }

      setUp(() {
        clearInteractions(mockCachingManager);
        clearInteractions(mockRefreshChangesEmailsInMailboxInteractor);
        stubDashboardForRefresh();
        refreshController = ThreadController(
          mockGetEmailsInMailboxInteractor,
          mockRefreshChangesEmailsInMailboxInteractor,
          mockLoadMoreEmailsInMailboxInteractor,
          mockGetEmailByIdInteractor,
          mockCleanAndGetEmailsInMailboxInteractor,
        );
        addTearDown(refreshController.onClose);
      });

      // The dashboard mock is shared by the whole file: later groups expect no email state.
      tearDown(() {
        when(mockMailboxDashBoardController.currentEmailState).thenReturn(null);
      });

      testWidgets(
        'WHEN the server cannot calculate the email changes since the current state '
        'THEN the email cache is cleared so the list reloads instead of staying stuck',
        (tester) async {
          // James answers cannotCalculateChanges when one change touches more
          // ids than maxChanges; every later push retries the same state.
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((_) => [
                Left(RefreshChangesAllEmailFailure(
                  CannotCalculateChangesMethodResponseException(),
                )),
              ]);

          await pushEmailState(tester);

          verifyRefreshExecuted().called(1);
          verify(mockCachingManager.clearAllEmailAndStateCache()).called(1);
        },
      );

      testWidgets(
        'WHEN a refresh stops while the server still has more email changes '
        'THEN the next page is requested without waiting for another push',
        (tester) async {
          // The last push of a burst carries the final state: if the drain
          // stops early, no later push comes to read the remaining pages.
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((call) => [
                Right(RefreshChangesAllEmailSuccess(
                  emailList: const [],
                  currentEmailState: jmap.State('cursor-$call'),
                  emailChangeResponse: EmailChangeResponse(
                    hasMoreChanges: call == 1,
                    newStateChanges: jmap.State('cursor-$call'),
                  ),
                )),
              ]);

          await pushEmailState(tester);

          verifyRefreshExecuted().called(2);
        },
      );

      testWidgets(
        'WHEN a web search is running and the server cannot calculate changes '
        'THEN the mailbox list does not replace the search results',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          clearInteractions(mockGetEmailsInMailboxInteractor);
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((_) => [
                Left(RefreshChangesAllEmailFailure(
                  CannotCalculateChangesMethodResponseException(),
                )),
              ]);

          await pushEmailState(tester);

          verify(mockCachingManager.clearAllEmailAndStateCache()).called(1);
          verifyNever(_fetchEmailsOf(mockGetEmailsInMailboxInteractor, any));
        },
      );

      testWidgets(
        'WHEN a web search is running and the server cannot calculate changes '
        'THEN the next push does not clear the cache again',
        (tester) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          jmap.State? appliedState = jmap.State('old-state');
          when(mockMailboxDashBoardController.currentEmailState)
              .thenAnswer((_) => appliedState);
          when(mockMailboxDashBoardController.setCurrentEmailState(any))
              .thenAnswer((invocation) {
            appliedState = invocation.positionalArguments.first as jmap.State?;
          });
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((_) => [
                Left(RefreshChangesAllEmailFailure(
                  CannotCalculateChangesMethodResponseException(),
                )),
              ]);

          await pushEmailState(tester);
          emailAction.value =
              RefreshChangeEmailAction(newState: jmap.State('new-state-2'));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)),
          );

          verify(mockCachingManager.clearAllEmailAndStateCache()).called(1);
        },
      );

      testWidgets(
        'WHEN a mobile search is running and the server cannot calculate changes '
        'THEN the mailbox list is reloaded',
        (tester) async {
          when(mockSearchController.isSearchEmailRunning).thenReturn(true);
          clearInteractions(mockGetEmailsInMailboxInteractor);
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((_) => [
                Left(RefreshChangesAllEmailFailure(
                  CannotCalculateChangesMethodResponseException(),
                )),
              ]);

          await pushEmailState(tester);

          verify(mockCachingManager.clearAllEmailAndStateCache()).called(1);
          verify(_fetchEmailsOf(mockGetEmailsInMailboxInteractor, any)).called(1);
        },
      );

      testWidgets(
        'WHEN a stopped drain returns the cursor it was asked from '
        'THEN it is not requested again',
        (tester) async {
          await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
          stubRefreshAnswers((_) => [
                Right(RefreshChangesAllEmailSuccess(
                  emailList: const [],
                  currentEmailState: jmap.State('old-state'),
                  emailChangeResponse: EmailChangeResponse(
                    hasMoreChanges: true,
                    newStateChanges: jmap.State('old-state'),
                  ),
                )),
              ]);

          await pushEmailState(tester);

          verifyRefreshExecuted().called(1);
        },
      );
    });
  });
}

Stream<Either<Failure, Success>> _fetchEmailsOf(
  MockGetEmailsInMailboxInteractor interactor,
  dynamic accountId,
) =>
    interactor.execute(
      any,
      accountId,
      limit: anyNamed('limit'),
      sort: anyNamed('sort'),
      emailFilter: anyNamed('emailFilter'),
      propertiesCreated: anyNamed('propertiesCreated'),
      propertiesUpdated: anyNamed('propertiesUpdated'),
      useCache: anyNamed('useCache'),
      forceEmailQuery: anyNamed('forceEmailQuery'),
      collapseThreads: anyNamed('collapseThreads'),
      getLatestChanges: anyNamed('getLatestChanges'),
    );
