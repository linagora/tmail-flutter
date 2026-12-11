import 'dart:async';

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
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/filter/filter.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/core/utc_date.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/extensions/presentation_email_extension.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:labels/model/label.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/home/data/exceptions/session_exceptions.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/search_controller.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/network_connection/presentation/network_connection_controller.dart';
import 'package:tmail_ui_user/features/thread/data/model/email_change_response.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';
import 'package:tmail_ui_user/features/thread/domain/model/filter_message_option.dart';
import 'package:tmail_ui_user/features/thread/domain/model/get_email_request.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/load_more_emails_state.dart';
import 'package:tmail_ui_user/features/thread/domain/state/refresh_changes_all_email_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/clean_and_get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/load_more_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/refresh_changes_emails_in_mailbox_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_more_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/presentation/extensions/handle_pull_to_refresh_list_email_extension.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/loading_more_status.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/presentation_label_mailbox.dart';
import 'package:tmail_ui_user/features/thread/presentation/filters/mailbox_filter_builder.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/session_fixtures.dart';
import 'thread_controller_folder_load_more_test.mocks.dart';

/// Thread view off, set explicitly so these tests never depend on
/// FORCE_EMAIL_QUERY or the local thread setting.
class _ThreadViewOffController extends ThreadController {
  _ThreadViewOffController(
    super.getEmailsInMailboxInteractor,
    super.refreshChangesEmailsInMailboxInteractor,
    super.loadMoreEmailsInMailboxInteractor,
    super.getEmailByIdInteractor,
    super.cleanAndGetEmailsInMailboxInteractor,
  );

  @override
  bool get shouldCollapseThreads => false;
}

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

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
/// Pins how folder load-more behaves with thread view off. These tests must
/// keep passing unchanged when the load-more code is restructured.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockSearchController mockSearchController;
  late MockMailboxDashBoardController mockMailboxDashBoardController;
  late MockGetEmailsInMailboxInteractor mockGetEmailsInMailboxInteractor;
  late MockRefreshChangesEmailsInMailboxInteractor mockRefreshChangesEmailsInMailboxInteractor;
  late MockLoadMoreEmailsInMailboxInteractor mockLoadMoreEmailsInMailboxInteractor;
  late MockGetEmailByIdInteractor mockGetEmailByIdInteractor;
  late MockCleanAndGetEmailsInMailboxInteractor mockCleanAndGetEmailsInMailboxInteractor;

  setUpAll(() {
    Get.testMode = true;
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    final authorizationInterceptors = MockAuthorizationInterceptors();
    Get.put<AuthorizationInterceptors>(authorizationInterceptors);
    Get.put<AuthorizationInterceptors>(
      authorizationInterceptors,
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(MockDynamicUrlInterceptors());
    Get.put<DeleteCredentialInteractor>(MockDeleteCredentialInteractor());
    Get.put<LogoutOidcInteractor>(MockLogoutOidcInteractor());
    Get.put<DeleteAuthorityOidcInteractor>(MockDeleteAuthorityOidcInteractor());
    Get.put<AppToast>(MockAppToast());
    Get.put<ImagePaths>(MockImagePaths());
    Get.put<ResponsiveUtils>(MockResponsiveUtils());
    Get.put<Uuid>(MockUuid());
    Get.put<ToastManager>(MockToastManager());
    Get.put<TwakeAppManager>(MockTwakeAppManager());

    mockSearchController = MockSearchController();
    mockMailboxDashBoardController = MockMailboxDashBoardController();
    mockGetEmailsInMailboxInteractor = MockGetEmailsInMailboxInteractor();
    mockRefreshChangesEmailsInMailboxInteractor =
        MockRefreshChangesEmailsInMailboxInteractor();
    mockLoadMoreEmailsInMailboxInteractor =
        MockLoadMoreEmailsInMailboxInteractor();
    mockGetEmailByIdInteractor = MockGetEmailByIdInteractor();
    mockCleanAndGetEmailsInMailboxInteractor =
        MockCleanAndGetEmailsInMailboxInteractor();

    Get.put<NetworkConnectionController>(MockNetworkConnectionController());
    Get.put<SearchController>(mockSearchController);
    Get.put<MailboxDashBoardController>(mockMailboxDashBoardController);
    ActiveAccountSourceFixtures.put(SessionFixtures.aliceSession);
    Get.put<SearchEmailInteractor>(MockSearchEmailInteractor());
    Get.put<SearchMoreEmailInteractor>(MockSearchMoreEmailInteractor());
  });

  final inboxId = MailboxId(Id('inbox'));
  final otherMailboxId = MailboxId(Id('other'));
  final inbox = PresentationMailbox(inboxId);
  const pageSize = ThreadConstants.maxCountEmails;

  /// Newest first, one minute apart, each email in its own thread unless
  /// [threadOf] says otherwise.
  List<PresentationEmail> makeEmails(
    int count, {
    int from = 0,
    MailboxId? mailboxId,
    String Function(int index)? threadOf,
  }) =>
      List.generate(count, (i) {
        final index = from + i;
        return PresentationEmail(
          id: EmailId(Id('email$index')),
          threadId: ThreadId(Id(threadOf?.call(index) ?? 'thread$index')),
          mailboxIds: {mailboxId ?? inboxId: true},
          receivedAt: UTCDate(
            DateTime.utc(2026, 1, 1).subtract(Duration(minutes: index)),
          ),
        );
      });

  late RxList<PresentationEmail> displayedEmails;
  late Rxn<PresentationMailbox> selectedMailbox;
  late Rx<FilterMessageOption> filterOption;
  late Rxn<EmailUIAction> emailUIAction;

  Session sessionWithoutMaxObjectsInGet() {
    final alice = SessionFixtures.aliceSession;
    return Session(
      Map.of(alice.capabilities)..remove(CapabilityIdentifier.jmapCore),
      {
        for (final entry in alice.accounts.entries)
          entry.key: Account(
            entry.value.name,
            entry.value.isPersonal,
            entry.value.isReadOnly,
            Map.of(entry.value.accountCapabilities)
              ..remove(CapabilityIdentifier.jmapCore),
          ),
      },
      Map.of(alice.primaryAccounts)..remove(CapabilityIdentifier.jmapCore),
      alice.username,
      alice.apiUrl,
      alice.downloadUrl,
      alice.uploadUrl,
      alice.eventSourceUrl,
      alice.state,
    );
  }

  ThreadController createController({
    List<PresentationEmail> listed = const [],
    PresentationMailbox? mailbox,
    FilterMessageOption filter = FilterMessageOption.all,
    Session? session,
    bool withoutSession = false,
  }) {
    PlatformInfo.isTestingForWeb = false;
    reset(mockGetEmailsInMailboxInteractor);
    reset(mockRefreshChangesEmailsInMailboxInteractor);
    reset(mockLoadMoreEmailsInMailboxInteractor);
    reset(mockCleanAndGetEmailsInMailboxInteractor);

    displayedEmails = RxList(listed);
    selectedMailbox = Rxn(mailbox ?? inbox);
    filterOption = Rx(filter);
    emailUIAction = Rxn();

    when(mockMailboxDashBoardController.sessionCurrent).thenReturn(
      withoutSession ? null : session ?? SessionFixtures.aliceSession,
    );
    when(mockMailboxDashBoardController.accountId)
        .thenReturn(Rxn(AccountFixtures.aliceAccountId));
    when(mockMailboxDashBoardController.selectedMailbox)
        .thenReturn(selectedMailbox);
    when(mockMailboxDashBoardController.filterMessageOption)
        .thenReturn(filterOption);
    when(mockMailboxDashBoardController.mapMailboxById).thenReturn({});
    when(mockMailboxDashBoardController.isSelectionEnabled()).thenReturn(false);
    when(mockMailboxDashBoardController.listEmailSelected).thenReturn(RxList());
    when(mockMailboxDashBoardController.currentSelectMode)
        .thenReturn(Rx(SelectMode.INACTIVE));
    when(mockMailboxDashBoardController.emailsInCurrentMailbox)
        .thenReturn(displayedEmails);
    when(mockMailboxDashBoardController.updateEmailList(any)).thenAnswer(
      (invocation) => displayedEmails.assignAll(
        invocation.positionalArguments.first as List<PresentationEmail>,
      ),
    );
    when(mockMailboxDashBoardController.isEmailListDisplayed).thenReturn(false);
    when(mockMailboxDashBoardController.isFirstSessionLoad).thenReturn(false);
    when(mockMailboxDashBoardController.emailUIAction).thenReturn(emailUIAction);
    when(mockMailboxDashBoardController.dashBoardAction).thenReturn(Rxn());
    when(mockMailboxDashBoardController.viewState)
        .thenReturn(Rx(Right(UIState.idle)));
    when(mockMailboxDashBoardController.currentEmailState)
        .thenReturn(jmap.State('old-state'));
    when(mockMailboxDashBoardController.searchController)
        .thenReturn(mockSearchController);
    when(mockSearchController.searchQuery).thenReturn(SearchQuery(''));
    when(mockSearchController.isSearchEmailRunning).thenReturn(false);
    when(mockLoadMoreEmailsInMailboxInteractor.execute(any))
        .thenAnswer((_) => const Stream.empty());

    final controller = _ThreadViewOffController(
      mockGetEmailsInMailboxInteractor,
      mockRefreshChangesEmailsInMailboxInteractor,
      mockLoadMoreEmailsInMailboxInteractor,
      mockGetEmailByIdInteractor,
      mockCleanAndGetEmailsInMailboxInteractor,
    );
    addTearDown(() {
      if (!controller.isClosed) controller.onClose();
      PlatformInfo.isTestingForWeb = false;
    });
    return controller;
  }

  Filter expectedFilter({
    required PresentationMailbox mailbox,
    FilterMessageOption filter = FilterMessageOption.all,
    PresentationEmail? oldestEmail,
  }) {
    return MailboxFilterBuilder(
      selectedMailbox: mailbox,
      filterMessageOption: filter,
    ).buildFilterCondition(oldestEmail: oldestEmail);
  }

  void answerLoadMore(Stream<Either<Failure, Success>> Function() answer) {
    when(mockLoadMoreEmailsInMailboxInteractor.execute(any))
        .thenAnswer((_) => answer());
  }

  void answerLoadMorePage(List<PresentationEmail> page, {int? serverEmailCount}) {
    answerLoadMore(() => Stream.value(Right(LoadMoreEmailsSuccess(
          page,
          serverEmailCount: serverEmailCount ?? page.length,
        ))));
  }

  List<GetEmailRequest> capturedLoadMoreRequests() {
    return verify(mockLoadMoreEmailsInMailboxInteractor.execute(captureAny))
        .captured
        .cast<GetEmailRequest>();
  }

  Future<GetEmailRequest> loadMore(ThreadController controller) async {
    controller.handleLoadMoreEmailsRequest();
    await pumpEventQueue();
    return capturedLoadMoreRequests().single;
  }

  void answerGetAll(Stream<Either<Failure, Success>> Function() answer) {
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
    )).thenAnswer((_) => answer());
  }

  VerificationResult verifyGetAll({
    dynamic limit,
    dynamic useCache,
    dynamic forceEmailQuery,
    dynamic collapseThreads,
  }) {
    return verify(mockGetEmailsInMailboxInteractor.execute(
      any,
      any,
      limit: limit ?? anyNamed('limit'),
      sort: anyNamed('sort'),
      emailFilter: anyNamed('emailFilter'),
      propertiesCreated: anyNamed('propertiesCreated'),
      propertiesUpdated: anyNamed('propertiesUpdated'),
      getLatestChanges: anyNamed('getLatestChanges'),
      useCache: useCache ?? anyNamed('useCache'),
      forceEmailQuery: forceEmailQuery ?? anyNamed('forceEmailQuery'),
      collapseThreads: collapseThreads ?? anyNamed('collapseThreads'),
    ));
  }

  void verifyNoGetAll() {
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
  }

  void answerRefresh(
    List<PresentationEmail> emails, {
    EmailChangeResponse? changes,
  }) {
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
    )).thenAnswer((_) => Stream.value(Right(RefreshChangesAllEmailSuccess(
          emailList: emails,
          currentMailboxId: selectedMailbox.value?.isVirtualFolder == true
              ? null
              : selectedMailbox.value?.id,
          currentEmailState: jmap.State('new-state'),
          emailChangeResponse: changes,
        ))));
  }

  List<dynamic> capturedRefreshArguments() {
    return verify(mockRefreshChangesEmailsInMailboxInteractor.execute(
      any,
      any,
      any,
      sort: anyNamed('sort'),
      limit: captureAnyNamed('limit'),
      propertiesCreated: anyNamed('propertiesCreated'),
      propertiesUpdated: anyNamed('propertiesUpdated'),
      emailFilter: anyNamed('emailFilter'),
      collapseThreads: captureAnyNamed('collapseThreads'),
    )).captured;
  }

  /// Starts the controller listeners, then lists [listed] so the peak count
  /// used by refreshes is [listed]'s length.
  Future<void> startAndList(
    ThreadController controller,
    List<PresentationEmail> listed,
  ) async {
    controller.onInit();
    await pumpEventQueue();
    displayedEmails.assignAll(listed);
    await pumpEventQueue();
  }

  Future<void> pushEmailStateChange() async {
    emailUIAction.value = RefreshChangeEmailAction(
      newState: jmap.State('new-state'),
    );
    await pumpEventQueue();
  }

  Future<void> mountShortViewport(
    WidgetTester tester,
    ThreadController controller,
  ) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        height: 600,
        child: ListView(controller: controller.listEmailController),
      ),
    ));
  }

  group('folder load-more with thread view off', () {
    group('request', () {
      test('pages from the oldest listed email by date, without a position', () async {
        final listed = makeEmails(pageSize);
        final controller = createController(listed: listed);

        final request = await loadMore(controller);

        expect(request.limit, UnsignedInt(pageSize));
        expect(request.position, isNull);
        expect(
          request.filter,
          expectedFilter(mailbox: inbox, oldestEmail: listed.last),
        );
        expect(request.lastEmailId, listed.last.id);
        expect(request.useCache, isTrue);
        expect(request.collapseThreads, isFalse);
        expect(request.filterOption, FilterMessageOption.all);
      });

      test('sends no date bound and no anchor email when nothing is listed', () async {
        final controller = createController();

        final request = await loadMore(controller);

        expect(request.filter, expectedFilter(mailbox: inbox));
        expect(request.lastEmailId, isNull);
        expect(request.position, isNull);
      });

      test('reads the server, not the cache, in the starred folder', () async {
        final listed = makeEmails(pageSize);
        final starred = PresentationMailbox.favoriteFolder;
        final controller = createController(listed: listed, mailbox: starred);

        final request = await loadMore(controller);

        expect(request.useCache, isFalse);
        expect(
          request.filter,
          expectedFilter(mailbox: starred, oldestEmail: listed.last),
        );
        expect(request.lastEmailId, listed.last.id);
      });

      test('keeps the message filter option and the date bound', () async {
        final listed = makeEmails(pageSize);
        final controller = createController(
          listed: listed,
          filter: FilterMessageOption.unread,
        );

        final request = await loadMore(controller);

        expect(request.filterOption, FilterMessageOption.unread);
        expect(
          request.filter,
          expectedFilter(
            mailbox: inbox,
            filter: FilterMessageOption.unread,
            oldestEmail: listed.last,
          ),
        );
      });
    });

    group('guards', () {
      test('sends no request while another list load is shown as running', () async {
        final controller = createController(listed: makeEmails(pageSize));
        controller.loadingMoreStatus.value = LoadingMoreStatus.running;

        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      test('reports a failure and allows a retry when there is no session', () async {
        final controller = createController(
          listed: makeEmails(pageSize),
          withoutSession: true,
        );

        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        expect(
          controller.viewState.value.fold((failure) => failure, (_) => null),
          isA<LoadMoreEmailsFailure>().having(
            (failure) => failure.exception,
            'exception',
            isA<NotFoundSessionException>(),
          ),
        );
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.completed);
        expect(controller.canLoadMore, isTrue);
      });
    });

    group('page result', () {
      test('appends a full page in order and allows more', () async {
        final listed = makeEmails(pageSize);
        final page = makeEmails(pageSize, from: pageSize);
        final controller = createController(listed: listed);
        answerLoadMorePage(page);

        await loadMore(controller);

        expect(displayedEmails.map((email) => email.id), [
          ...listed.map((email) => email.id),
          ...page.map((email) => email.id),
        ]);
        expect(controller.canLoadMore, isTrue);
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.completed);
      });

      test('drops emails that left the folder', () async {
        final listed = makeEmails(pageSize);
        final inFolder = makeEmails(1, from: pageSize);
        final elsewhere = makeEmails(1, from: pageSize + 1, mailboxId: otherMailboxId);
        final controller = createController(listed: listed);
        answerLoadMorePage([...inFolder, ...elsewhere]);

        await loadMore(controller);

        expect(displayedEmails.length, pageSize + 1);
        expect(displayedEmails.last.id, inFolder.single.id);
      });

      test('keeps emails from any mailbox in the starred folder', () async {
        final listed = makeEmails(pageSize);
        final elsewhere = makeEmails(2, from: pageSize, mailboxId: otherMailboxId);
        final controller = createController(
          listed: listed,
          mailbox: PresentationMailbox.favoriteFolder,
        );
        answerLoadMorePage(elsewhere);

        await loadMore(controller);

        expect(displayedEmails.length, pageSize + 2);
      });

      test('lists two emails of the same thread as two rows', () async {
        final listed = makeEmails(pageSize, threadOf: (_) => 'shared');
        final page = makeEmails(2, from: pageSize, threadOf: (_) => 'shared');
        final controller = createController(listed: listed);
        answerLoadMorePage(page);

        await loadMore(controller);

        expect(displayedEmails.length, pageSize + 2);
      });

      test('shows the spinner when the interactor reports loading', () async {
        final controller = createController(listed: makeEmails(pageSize));
        answerLoadMore(() => Stream.value(Right(LoadingMoreEmails())));

        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.running);
      });

      testWidgets('loads the next page on its own while the list is shorter than the screen',
          (tester) async {
        final listed = makeEmails(pageSize);
        final page = makeEmails(pageSize, from: pageSize);
        final controller = createController(listed: listed);
        await mountShortViewport(tester, controller);
        var call = 0;
        answerLoadMore(() {
          call++;
          return Stream.value(Right(LoadMoreEmailsSuccess(
            call == 1 ? page : const [],
            serverEmailCount: call == 1 ? pageSize : 0,
          )));
        });

        controller.handleLoadMoreEmailsRequest();
        await tester.pumpAndSettle();

        final requests = capturedLoadMoreRequests();
        expect(requests.length, 2);
        expect(requests.last.lastEmailId, page.last.id);
        expect(controller.canLoadMore, isFalse);
      });
    });

    group('auto-load decided on the laid-out list', () {
      final otherFolder = PresentationMailbox(MailboxId(Id('other-folder')));

      tearDown(() => PlatformInfo.isTestingForWeb = false);

      Future<void> mountRows(
        WidgetTester tester,
        ThreadController controller, {
        required double rowHeight,
      }) async {
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            height: 600,
            child: Obx(() => ListView(
              controller: controller.listEmailController,
              children: [
                for (final _ in displayedEmails) SizedBox(height: rowHeight),
              ],
            )),
          ),
        ));
      }

      void completeFirstPage(ThreadController controller, List<PresentationEmail> page) {
        displayedEmails.assignAll(page);
        controller.viewState.value = Right(GetAllEmailSuccess(emailList: page));
        controller.onDone();
      }

      void answerPagesThenEnd(int pageCount) {
        var call = 0;
        answerLoadMore(() {
          call++;
          final hasPage = call <= pageCount;
          return Stream.value(Right(LoadMoreEmailsSuccess(
            hasPage ? makeEmails(pageSize, from: call * pageSize) : const [],
            serverEmailCount: hasPage ? pageSize : 0,
          )));
        });
      }

      testWidgets('on web, loads more when short rows leave a tall screen unfilled',
          (tester) async {
        final controller = createController();
        PlatformInfo.isTestingForWeb = true;
        await mountRows(tester, controller, rowHeight: 10);
        answerPagesThenEnd(0);

        completeFirstPage(controller, makeEmails(pageSize));
        await tester.pumpAndSettle();

        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
      });

      testWidgets('keeps loading short rows on a tall screen until the list scrolls',
          (tester) async {
        final controller = createController();
        await mountRows(tester, controller, rowHeight: 10);
        answerPagesThenEnd(5);

        completeFirstPage(controller, makeEmails(pageSize));
        await tester.pumpAndSettle();

        expect(capturedLoadMoreRequests().length, 3);
        expect(displayedEmails.length, 4 * pageSize);
        expect(controller.listEmailController.position.maxScrollExtent, greaterThan(0));
      });

      testWidgets('on web, does not load more when the first page already scrolls, even if the row estimate fits',
          (tester) async {
        final controller = createController();
        PlatformInfo.isTestingForWeb = true;
        controller.browserInnerHeightReader = () => 1000;
        await mountRows(tester, controller, rowHeight: 40);
        answerPagesThenEnd(5);

        completeFirstPage(controller, makeEmails(pageSize));
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      for (final (innerHeight, loadsMore) in [(1000, true), (600, false)]) {
        testWidgets('on web, falls back to the row estimate when the list is not on screen '
            '(browser height $innerHeight, loads more: $loadsMore)', (tester) async {
          final controller = createController();
          PlatformInfo.isTestingForWeb = true;
          controller.browserInnerHeightReader = () => innerHeight;
          await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
          answerPagesThenEnd(0);

          completeFirstPage(controller, makeEmails(pageSize));
          await tester.pumpAndSettle();

          expect(controller.listEmailController.hasClients, isFalse);
          if (loadsMore) {
            verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
          } else {
            verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
          }
        });
      }

      testWidgets('on web, does not load more from the row estimate when the browser height is unknown',
          (tester) async {
        final controller = createController();
        PlatformInfo.isTestingForWeb = true;
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        answerPagesThenEnd(0);

        completeFirstPage(controller, makeEmails(pageSize));
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      testWidgets('loads more after a failed first read when the list does not fill the screen',
          (tester) async {
        final controller = createController(listed: makeEmails(5));
        await mountRows(tester, controller, rowHeight: 20);
        answerPagesThenEnd(0);
        controller.canLoadMore = true;

        controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
        controller.onDone();
        await tester.pumpAndSettle();

        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
      });

      testWidgets('drops a check queued for a list that was reloaded before the frame',
          (tester) async {
        final controller = createController();
        await mountRows(tester, controller, rowHeight: 10);
        final pendingRead = StreamController<Either<Failure, Success>>();
        addTearDown(pendingRead.close);
        answerGetAll(() => pendingRead.stream);
        answerPagesThenEnd(0);

        controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
        controller.onDone();
        controller.getAllEmailAction();
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      for (final isWeb in [true, false]) {
        testWidgets('${isWeb ? 'on web' : 'on mobile'}, decides on the rows of the opened folder, not the previous one',
            (tester) async {
          final controller = createController(listed: makeEmails(2 * pageSize, from: 500));
          PlatformInfo.isTestingForWeb = isWeb;
          await mountRows(tester, controller, rowHeight: 20);
          await tester.pumpAndSettle();
          answerPagesThenEnd(0);

          completeFirstPage(controller, makeEmails(pageSize));
          await tester.pumpAndSettle();

          verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
        });
      }

      testWidgets('drops the decision when another folder opens before the list is laid out',
          (tester) async {
        final controller = createController();
        PlatformInfo.isTestingForWeb = true;
        await mountRows(tester, controller, rowHeight: 10);
        answerPagesThenEnd(5);

        completeFirstPage(controller, makeEmails(pageSize));
        selectedMailbox.value = otherFolder;
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      testWidgets('refills the list when a push refresh leaves it shorter than the screen',
          (tester) async {
        final listed = makeEmails(2 * pageSize);
        final controller = createController();
        answerRefresh(
          listed.take(10).toList(),
          changes: EmailChangeResponse(destroyed: [listed.last.id!]),
        );
        await mountRows(tester, controller, rowHeight: 20);
        controller.onInit();
        await tester.pump();
        displayedEmails.assignAll(listed);
        await tester.pumpAndSettle();
        answerPagesThenEnd(0);

        emailUIAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pumpAndSettle();

        expect(displayedEmails.length, 10);
        verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
      });

      testWidgets('keeps load-more on when a push refresh lands after a failed read, before the list is laid out',
          (tester) async {
        final listed = makeEmails(2 * pageSize);
        final controller = createController();
        answerRefresh(listed, changes: EmailChangeResponse(destroyed: [EmailId(Id('gone'))]));
        await mountRows(tester, controller, rowHeight: 40);
        controller.onInit();
        await tester.pump();
        displayedEmails.assignAll(listed);
        await tester.pumpAndSettle();
        answerGetAll(() => const Stream.empty());
        final pullToRefresh = controller.onRefresh();
        await tester.pump(const Duration(milliseconds: 300));
        await pullToRefresh;

        controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
        controller.onDone();
        emailUIAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pumpAndSettle();

        expect(controller.canLoadMore, isTrue);
      });

      testWidgets('turns load-more back on when a full refresh follows a failed read that stopped it',
          (tester) async {
        final listed = makeEmails(2 * pageSize);
        final controller = createController();
        answerRefresh(listed, changes: EmailChangeResponse(updated: [listed.first.toEmail()]));
        await mountRows(tester, controller, rowHeight: 40);
        controller.onInit();
        await tester.pump();
        displayedEmails.assignAll(listed);
        await tester.pumpAndSettle();
        controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
        controller.onDone();
        await tester.pumpAndSettle();
        expect(controller.canLoadMore, isFalse);

        emailUIAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pumpAndSettle();

        expect(controller.canLoadMore, isTrue);
      });

      testWidgets('turns load-more back on when a short refresh follows a failed read that stopped it',
          (tester) async {
        final listed = makeEmails(2 * pageSize);
        final controller = createController();
        answerRefresh(listed.skip(1).toList(), changes: EmailChangeResponse(destroyed: [listed.first.id!]));
        await mountRows(tester, controller, rowHeight: 40);
        controller.onInit();
        await tester.pump();
        displayedEmails.assignAll(listed);
        await tester.pumpAndSettle();
        controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
        controller.onDone();
        await tester.pumpAndSettle();
        expect(controller.canLoadMore, isFalse);

        emailUIAction.value = RefreshChangeEmailAction(newState: jmap.State('new-state'));
        await tester.pumpAndSettle();

        expect(controller.canLoadMore, isTrue);
      });

      testWidgets('drops a check queued before a clean-cache refresh cleared the list',
          (tester) async {
        final controller = createController();
        await mountRows(tester, controller, rowHeight: 10);
        answerPagesThenEnd(0);
        final pendingRead = StreamController<Either<Failure, Success>>();
        addTearDown(pendingRead.close);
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
        )).thenAnswer((_) => pendingRead.stream);

        completeFirstPage(controller, makeEmails(pageSize));
        await controller.onCleanAndRefresh();
        await tester.pumpAndSettle();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      for (final (rowHeight, loadsMore) in [(10.0, true), (40.0, false)]) {
        testWidgets('on web, ${loadsMore ? 'loads more when a browser resize leaves the list unfilled' : 'does not load more on a browser resize when the list scrolls'}',
            (tester) async {
          final controller = createController();
          PlatformInfo.isTestingForWeb = true;
          await mountRows(tester, controller, rowHeight: 40);
          answerPagesThenEnd(0);
          completeFirstPage(controller, makeEmails(pageSize));
          await tester.pumpAndSettle();

          await mountRows(tester, controller, rowHeight: rowHeight);
          controller.handleBrowserResize();
          await tester.pumpAndSettle();

          if (loadsMore) {
            verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
          } else {
            verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
          }
        });
      }

      final specialFolders = {
        'action required': PresentationMailbox.actionRequiredFolder,
        'starred': PresentationMailbox.favoriteFolder,
        'label': PresentationLabelMailbox(
          MailboxId(Id('label-work')),
          Label(id: Id('label-work'), displayName: 'Work'),
        ),
      };
      for (final isWeb in [true, false]) {
        final platform = isWeb ? 'on web' : 'on mobile';

        for (final MapEntry(key: name, value: folder) in specialFolders.entries) {
          for (final (rowHeight, loadsMore) in [(10.0, true), (40.0, false)]) {
            testWidgets('$platform, in the $name folder, ${loadsMore ? 'loads more when the first page leaves the screen unfilled' : 'does not load more when the first page already scrolls'}',
                (tester) async {
              final controller = createController(mailbox: folder);
              PlatformInfo.isTestingForWeb = isWeb;
              await mountRows(tester, controller, rowHeight: rowHeight);
              answerPagesThenEnd(0);

              completeFirstPage(controller, makeEmails(pageSize));
              await tester.pumpAndSettle();

              if (loadsMore) {
                verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
              } else {
                verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
              }
            });
          }
        }

        testWidgets('$platform, does not load more when the first page already scrolls',
            (tester) async {
          final controller = createController();
          PlatformInfo.isTestingForWeb = isWeb;
          await mountRows(tester, controller, rowHeight: 40);
          answerPagesThenEnd(5);

          completeFirstPage(controller, makeEmails(pageSize));
          await tester.pumpAndSettle();

          expect(controller.canLoadMore, isTrue);
          verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        });

        testWidgets('$platform, does not load more after a short first page, even when the list does not fill the screen',
            (tester) async {
          final controller = createController();
          PlatformInfo.isTestingForWeb = isWeb;
          await mountRows(tester, controller, rowHeight: 10);
          answerPagesThenEnd(5);

          completeFirstPage(controller, makeEmails(pageSize - 1));
          await tester.pumpAndSettle();

          expect(controller.canLoadMore, isFalse);
          verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        });

        testWidgets('$platform, sends one page request when several checks land in the same frame',
            (tester) async {
          final controller = createController();
          PlatformInfo.isTestingForWeb = isWeb;
          await mountRows(tester, controller, rowHeight: 10);
          final pendingPage = StreamController<Either<Failure, Success>>();
          addTearDown(pendingPage.close);
          answerLoadMore(() => pendingPage.stream);

          completeFirstPage(controller, makeEmails(pageSize));
          controller.onDone();
          if (isWeb) controller.handleBrowserResize();
          await tester.pump();

          verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
          expect(controller.loadingMoreStatus.value, LoadingMoreStatus.running);
        });

        testWidgets('$platform, turns load-more off after a failed first read when the list already scrolls',
            (tester) async {
          final controller = createController(listed: makeEmails(pageSize));
          PlatformInfo.isTestingForWeb = isWeb;
          controller.browserInnerHeightReader = () => 2000;
          await mountRows(tester, controller, rowHeight: 40);
          answerPagesThenEnd(5);
          controller.canLoadMore = true;
          controller.loadingMoreStatus.value = LoadingMoreStatus.completed;

          controller.viewState.value = Left(GetAllEmailFailure(Exception('network')));
          controller.onDone();
          await tester.pumpAndSettle();

          expect(controller.canLoadMore, isFalse);
          expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
          verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
        });
      }

      // Web falls back to the row estimate once the list is gone, so without the
      // closed guard a closed controller would still send a page request.
      testWidgets('on web, drops a check queued before the controller closed',
          (tester) async {
        final controller = createController();
        PlatformInfo.isTestingForWeb = true;
        controller.browserInnerHeightReader = () => 2000;
        await mountRows(tester, controller, rowHeight: 10);

        completeFirstPage(controller, makeEmails(pageSize));
        controller.onDelete();
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
      });

      for (final (rowHeight, loadsMore) in [(10.0, true), (40.0, false)]) {
        testWidgets('with FORCE_EMAIL_QUERY on,${loadsMore ? 'loads more after a forced first query that leaves the screen unfilled' : 'does not load more after a forced first query that already scrolls'}',
            (tester) async {
          dotenv.testLoad(mergeWith: {'FORCE_EMAIL_QUERY': 'true'});
          addTearDown(() => dotenv.testLoad());
          final controller = createController();
          await mountRows(tester, controller, rowHeight: rowHeight);
          final page = makeEmails(pageSize);
          answerGetAll(() => Stream.value(Right(GetAllEmailSuccess(emailList: page))));
          answerPagesThenEnd(0);

          PlatformInfo.isTestingForWeb = true;
          controller.getAllEmailAction(forceEmailQuery: controller.forceEmailQuery);
          // The web result path builds email URLs from Uri.base, which is a file URI in tests.
          PlatformInfo.isTestingForWeb = false;
          await tester.pumpAndSettle();

          verifyGetAll(forceEmailQuery: true).called(1);
          if (loadsMore) {
            verify(mockLoadMoreEmailsInMailboxInteractor.execute(any)).called(1);
          } else {
            verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));
          }
        });
      }
    });

    group('failures and errors', () {
      test('keeps the list and allows a retry after a failed page', () async {
        final listed = makeEmails(pageSize);
        final controller = createController(listed: listed);
        answerLoadMore(() => Stream.value(Left(LoadMoreEmailsFailure(Exception('network')))));

        await loadMore(controller);

        expect(displayedEmails.length, pageSize);
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.completed);
        expect(controller.canLoadMore, isTrue);
      });

      test('stops the spinner on an urgent exception', () async {
        final controller = createController(listed: makeEmails(pageSize));
        PlatformInfo.isTestingForWeb = true;
        controller.loadingMoreStatus.value = LoadingMoreStatus.running;

        controller.handleUrgentException();

        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
      });

      test('leaves a finished load-more as finished on an unhandled error', () async {
        final controller = createController(listed: makeEmails(pageSize));
        controller.loadingMoreStatus.value = LoadingMoreStatus.completed;

        controller.handleErrorViewState(Exception('boom'), StackTrace.empty);

        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.completed);
      });
    });

    group('websocket refresh of a folder', () {
      test('reads back every listed email, beyond the server get limit', () async {
        final listed = makeEmails(600);
        final controller = createController();
        answerRefresh(listed);
        await startAndList(controller, listed);

        await pushEmailStateChange();

        expect(capturedRefreshArguments(), [UnsignedInt(600), false]);
      });

      test('reads back every listed email when the session has no get limit', () async {
        final listed = makeEmails(120);
        final controller = createController(session: sessionWithoutMaxObjectsInGet());
        answerRefresh(listed);
        await startAndList(controller, listed);

        await pushEmailStateChange();

        expect(capturedRefreshArguments(), [UnsignedInt(120), false]);
      });

      group('load-more of a folder already read to its end', () {
        /// Lists [listed] with load-more off, pushes a refresh that returns
        /// [refreshed] with [changes], and returns whether load-more is back on.
        Future<bool> canLoadMoreAfterRefresh({
          required List<PresentationEmail> listed,
          required List<PresentationEmail> refreshed,
          EmailChangeResponse? changes,
          PresentationMailbox? mailbox,
          FilterMessageOption filter = FilterMessageOption.all,
        }) async {
          final controller = createController(mailbox: mailbox, filter: filter);
          answerRefresh(refreshed, changes: changes);
          await startAndList(controller, listed);
          controller.canLoadMore = false;
          await pushEmailStateChange();
          return controller.canLoadMore;
        }

        final listed = makeEmails(5);
        final fullPage = makeEmails(pageSize);
        final arrived = makeEmails(pageSize + 5);
        final archive = MailboxId(Id('archive'));
        final workKeyword = KeyWordIdentifier('work');
        final workLabel = PresentationLabelMailbox(
          MailboxId(Id('label-work')),
          Label(id: Id('label-work'), displayName: 'Work', keyword: workKeyword),
        );
        ({
          String name,
          List<PresentationEmail> listed,
          List<PresentationEmail> refreshed,
          EmailChangeResponse changes,
          bool canLoadMore,
          PresentationMailbox? mailbox,
          FilterMessageOption filter,
        }) refreshCase({
          required String name,
          required List<PresentationEmail> listed,
          required List<PresentationEmail> refreshed,
          required EmailChangeResponse changes,
          required bool canLoadMore,
          PresentationMailbox? mailbox,
          FilterMessageOption filter = FilterMessageOption.all,
        }) =>
            (
              name: name,
              listed: listed,
              refreshed: refreshed,
              changes: changes,
              canLoadMore: canLoadMore,
              mailbox: mailbox,
              filter: filter,
            );

        final cases = [
          refreshCase(
            name: 'stays off when the first email arrives in an empty folder',
            listed: [],
            refreshed: listed.take(1).toList(),
            changes: EmailChangeResponse(created: [listed.first.toEmail()]),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when a listed email is marked as read',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(updated: [fullPage.first.toEmail()]),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when a listed email is destroyed',
            listed: fullPage,
            refreshed: fullPage.skip(1).toList(),
            changes: EmailChangeResponse(destroyed: [fullPage.first.id!]),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when a listed email moves to another folder',
            listed: listed,
            refreshed: listed.skip(1).toList(),
            changes: EmailChangeResponse(updated: [makeEmails(1, mailboxId: archive).first.toEmail()]),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when an email of another folder changes',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(
              created: [makeEmails(1, from: 50, mailboxId: archive).first.toEmail()],
            ),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when a new email arrives in a folder shorter than a page',
            listed: makeEmails(5, from: 1),
            refreshed: makeEmails(6),
            changes: EmailChangeResponse(created: [listed.first.toEmail()]),
            canLoadMore: false,
          ),
          refreshCase(
            name: 'stays off when an email of the label list mailbox changes without the label',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(created: [makeEmails(1, from: 50).first.toEmail()]),
            canLoadMore: false,
            mailbox: workLabel,
          ),
          refreshCase(
            name: 'stays off when an email outside the quick filter changes',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(updated: [
              makeEmails(1, from: 50).first.toEmail().copyWith(keywords: {KeyWordIdentifier.emailSeen: true}),
            ]),
            canLoadMore: false,
            filter: FilterMessageOption.unread,
          ),
          refreshCase(
            name: 'turns on when a new email pushes the oldest listed one past the refresh',
            listed: makeEmails(pageSize, from: 1),
            refreshed: fullPage,
            changes: EmailChangeResponse(created: [fullPage.first.toEmail()]),
            canLoadMore: true,
          ),
          refreshCase(
            name: 'turns on when an older email gets the label of the list',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(updated: [
              makeEmails(1, from: 50).first.toEmail().copyWith(keywords: {workKeyword: true}),
            ]),
            canLoadMore: true,
            mailbox: workLabel,
          ),
          refreshCase(
            name: 'turns on when more emails arrive in an empty folder than a refresh reads',
            listed: [],
            refreshed: arrived.take(pageSize).toList(),
            changes: EmailChangeResponse(created: arrived.map((email) => email.toEmail()).toList()),
            canLoadMore: true,
          ),
          refreshCase(
            name: 'turns on when an email older than the listed ones moves in',
            listed: fullPage,
            refreshed: fullPage,
            changes: EmailChangeResponse(updated: [makeEmails(1, from: 50).first.toEmail()]),
            canLoadMore: true,
          ),
        ];

        for (final testCase in cases) {
          test(testCase.name, () async {
            final canLoadMore = await canLoadMoreAfterRefresh(
              listed: testCase.listed,
              refreshed: testCase.refreshed,
              changes: testCase.changes,
              mailbox: testCase.mailbox,
              filter: testCase.filter,
            );

            expect(canLoadMore, testCase.canLoadMore);
          });
        }

        test('stays on when it was already on and the refresh is short', () async {
          final listed = makeEmails(5);
          final controller = createController();
          answerRefresh(listed.take(3).toList());
          await startAndList(controller, listed);

          await pushEmailStateChange();

          expect(controller.canLoadMore, isTrue);
        });
      });

      test('still appends a page requested before the refresh landed', () async {
        final listed = makeEmails(pageSize);
        final page = makeEmails(pageSize, from: pageSize);
        final controller = createController();
        answerRefresh(listed);
        await startAndList(controller, listed);
        final pending = StreamController<Either<Failure, Success>>();
        addTearDown(pending.close);
        answerLoadMore(() => pending.stream);
        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        await pushEmailStateChange();
        pending.add(Right(LoadMoreEmailsSuccess(page, serverEmailCount: pageSize)));
        await pumpEventQueue();

        expect(displayedEmails.length, 2 * pageSize);
        expect(displayedEmails.last.id, page.last.id);
      });

      test('keeps the selection of listed emails', () async {
        final listed = makeEmails(pageSize);
        final controller = createController();
        answerRefresh(listed);
        await startAndList(controller, [
          listed.first.toSelectedEmail(selectMode: SelectMode.ACTIVE),
          ...listed.skip(1),
        ]);

        await pushEmailStateChange();

        expect(displayedEmails.first.selectMode, SelectMode.ACTIVE);
        expect(
          displayedEmails.skip(1).every((email) => email.selectMode != SelectMode.ACTIVE),
          isTrue,
        );
      });
    });

    group('websocket refresh of the starred folder', () {
      test('reads the listed count again from the server and replaces the list', () async {
        final listed = makeEmails(40, mailboxId: otherMailboxId);
        final refreshed = makeEmails(40, from: 100, mailboxId: otherMailboxId);
        final controller = createController(mailbox: PresentationMailbox.favoriteFolder);
        answerRefresh(listed);
        answerGetAll(() => Stream.value(Right(GetAllEmailSuccess(emailList: refreshed))));
        await startAndList(controller, listed);

        await pushEmailStateChange();

        verifyGetAll(
          limit: UnsignedInt(40),
          useCache: false,
          collapseThreads: false,
        ).called(1);
        expect(displayedEmails.map((email) => email.id), refreshed.map((email) => email.id));
      });

      test('caps the server read at the session get limit', () async {
        final listed = makeEmails(600, mailboxId: otherMailboxId);
        final controller = createController(mailbox: PresentationMailbox.favoriteFolder);
        answerRefresh(listed);
        answerGetAll(() => const Stream.empty());
        await startAndList(controller, listed);

        await pushEmailStateChange();

        verifyGetAll(limit: UnsignedInt(500), useCache: false).called(1);
      });

      test('turns load-more off when the read fails', () async {
        final listed = makeEmails(40, mailboxId: otherMailboxId);
        final controller = createController(mailbox: PresentationMailbox.favoriteFolder);
        answerRefresh(listed);
        answerGetAll(() => Stream.value(Left(GetAllEmailFailure(Exception('network')))));
        await startAndList(controller, listed);

        await pushEmailStateChange();
        WidgetsBinding.instance
          ..handleBeginFrame(null)
          ..handleDrawFrame();

        expect(controller.canLoadMore, isFalse);
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
      });

      test('loads more only once the refresh has replaced the list', () async {
        final listed = makeEmails(40, mailboxId: otherMailboxId);
        final refreshed = makeEmails(40, from: 100, mailboxId: otherMailboxId);
        final controller = createController(mailbox: PresentationMailbox.favoriteFolder);
        answerRefresh(listed);
        final pendingRead = StreamController<Either<Failure, Success>>();
        addTearDown(pendingRead.close);
        answerGetAll(() => pendingRead.stream);
        await startAndList(controller, listed);

        await pushEmailStateChange();
        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        verifyNever(mockLoadMoreEmailsInMailboxInteractor.execute(any));

        pendingRead.add(Right(GetAllEmailSuccess(emailList: refreshed)));
        await pendingRead.close();
        await pumpEventQueue();

        final request = capturedLoadMoreRequests().single;
        expect(request.lastEmailId, refreshed.last.id);
      });

      test('sends again a page dropped by the refresh, from the refreshed list', () async {
        final listed = makeEmails(40, mailboxId: otherMailboxId);
        final refreshed = makeEmails(40, from: 100, mailboxId: otherMailboxId);
        final stalePage = makeEmails(pageSize, from: 40, mailboxId: otherMailboxId);
        final controller = createController(mailbox: PresentationMailbox.favoriteFolder);
        answerRefresh(listed);
        answerGetAll(() => Stream.value(Right(GetAllEmailSuccess(emailList: refreshed))));
        await startAndList(controller, listed);
        final pendingPage = StreamController<Either<Failure, Success>>();
        addTearDown(pendingPage.close);
        var call = 0;
        answerLoadMore(() => ++call == 1 ? pendingPage.stream : const Stream.empty());
        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        await pushEmailStateChange();
        pendingPage.add(Right(LoadMoreEmailsSuccess(stalePage, serverEmailCount: pageSize)));
        await pumpEventQueue();

        expect(displayedEmails.map((email) => email.id), refreshed.map((email) => email.id));
        final requests = capturedLoadMoreRequests();
        expect(requests.length, 2);
        expect(requests.last.lastEmailId, refreshed.last.id);
      });
    });

    group('user refresh actions', () {
      test('pull-to-refresh reloads the folder without forcing a server query', () async {
        final controller = createController(listed: makeEmails(pageSize));
        answerGetAll(() => const Stream.empty());

        await controller.onRefresh();

        verifyGetAll(forceEmailQuery: false, collapseThreads: false).called(1);
        expect(controller.canLoadMore, isFalse);
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
      });

      test('deep refresh clears the list and reloads one page through the clean-cache path', () async {
        final controller = createController(listed: makeEmails(pageSize));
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

        await controller.onCleanAndRefresh();

        expect(displayedEmails, isEmpty);
        verify(mockCleanAndGetEmailsInMailboxInteractor.execute(
          any,
          any,
          limit: UnsignedInt(pageSize),
          sort: anyNamed('sort'),
          emailFilter: anyNamed('emailFilter'),
          propertiesCreated: anyNamed('propertiesCreated'),
          propertiesUpdated: anyNamed('propertiesUpdated'),
          getLatestChanges: anyNamed('getLatestChanges'),
          useCache: anyNamed('useCache'),
        )).called(1);
        verifyNoGetAll();
      });

      test('refresh-all re-enables load-more and reloads the folder', () async {
        final controller = createController(listed: makeEmails(pageSize));
        answerGetAll(() => const Stream.empty());
        controller.canLoadMore = false;
        controller.loadingMoreStatus.value = LoadingMoreStatus.completed;

        await controller.refreshAllEmail();

        expect(controller.canLoadMore, isTrue);
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
        verifyGetAll(forceEmailQuery: false, collapseThreads: false).called(1);
      });

      test('drops a page requested before the folder was reloaded', () async {
        final listed = makeEmails(pageSize);
        final page = makeEmails(pageSize, from: pageSize);
        final controller = createController(listed: listed);
        answerGetAll(() => const Stream.empty());
        final pending = StreamController<Either<Failure, Success>>();
        addTearDown(pending.close);
        answerLoadMore(() => pending.stream);
        controller.handleLoadMoreEmailsRequest();
        await pumpEventQueue();

        controller.getAllEmailAction();
        pending.add(Right(LoadMoreEmailsSuccess(page, serverEmailCount: pageSize)));
        await pumpEventQueue();

        expect(displayedEmails.map((email) => email.id), listed.map((email) => email.id));
        expect(controller.loadingMoreStatus.value, LoadingMoreStatus.idle);
      });
    });
  });
}
