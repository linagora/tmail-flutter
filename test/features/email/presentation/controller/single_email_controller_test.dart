import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/pdf_viewer/pdf_viewer.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide State;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/calendar_event_capability.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/calendar/calendar_event.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mdn/disposition.dart';
import 'package:jmap_dart_client/jmap/mdn/mdn.dart';
import 'package:model/email/email_action_type.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/email/domain/state/send_receipt_to_sender_state.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded_cache.dart';
import 'package:tmail_ui_user/features/email/presentation/providers/email_loaded_cache_provider.dart';
import 'package:tmail_ui_user/features/thread_detail/presentation/thread_detail_controller.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/email_property.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/download/presentation/controllers/download_controller.dart';
import 'package:tmail_ui_user/features/email/data/datasource/calendar_event_datasource.dart';
import 'package:tmail_ui_user/features/email/data/datasource/html_datasource.dart';
import 'package:tmail_ui_user/features/email/data/datasource_impl/html_datasource_impl.dart';
import 'package:tmail_ui_user/features/email/data/local/html_analyzer.dart';
import 'package:tmail_ui_user/features/email/data/repository/calendar_event_repository_impl.dart';
import 'package:tmail_ui_user/features/email/domain/model/event_action.dart';
import 'package:tmail_ui_user/features/email/domain/model/send_receipt_to_sender_request.dart';
import 'package:tmail_ui_user/features/email/domain/state/get_email_content_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/parse_calendar_event_state.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/calendar_event_accept_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/calendar_event_counter_accept_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/calendar_event_reject_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/get_email_content_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/mark_as_email_read_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/mark_as_star_email_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/maybe_calendar_event_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/parse_calendar_event_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/print_email_interactor.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/store_opened_email_interactor.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/email/presentation/bindings/calendar_event_interactor_bindings.dart';
import 'package:tmail_ui_user/features/email/domain/usecases/send_receipt_to_sender_interactor.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/email_address_bottom_sheet_builder.dart';
import 'package:tmail_ui_user/features/email/presentation/model/blob_calendar_event.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/get_all_identities_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/features/rules_filter_creator/presentation/model/rules_filter_creator_arguments.dart';
import 'package:tmail_ui_user/features/upload/data/network/file_uploader.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/cache_exception_thrower.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../../../fixtures/account_fixtures.dart';
import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/route_arguments_recorder.dart';
import 'single_email_controller_test.mocks.dart';
import '../../../../fixtures/account_identities_fixtures.dart';
import '../../../../fixtures/widget_fixtures.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

@GenerateNiceMocks([
  MockSpec<GetEmailContentInteractor>(),
  MockSpec<MarkAsEmailReadInteractor>(),
  MockSpec<MarkAsStarEmailInteractor>(),
  MockSpec<GetAllIdentitiesInteractor>(),
  MockSpec<StoreOpenedEmailInteractor>(),
  MockSpec<MailboxDashBoardController>(fallbackGenerators: fallbackGenerators),
  MockSpec<DownloadController>(fallbackGenerators: fallbackGenerators),
  MockSpec<DownloadManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<CachingManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<LanguageCacheManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<AuthorizationInterceptors>(),
  MockSpec<DynamicUrlInterceptors>(),
  MockSpec<DeleteCredentialInteractor>(),
  MockSpec<LogoutOidcInteractor>(),
  MockSpec<DeleteAuthorityOidcInteractor>(),
  MockSpec<AppToast>(),
  MockSpec<ImagePaths>(),
  MockSpec<ResponsiveUtils>(),
  MockSpec<Uuid>(),
  MockSpec<PrintEmailInteractor>(),
  MockSpec<ComposerManager>(),
  MockSpec<AcceptCalendarEventInteractor>(),
  MockSpec<MaybeCalendarEventInteractor>(),
  MockSpec<RejectCalendarEventInteractor>(),
  MockSpec<PrintUtils>(),
  MockSpec<ToastManager>(),
  MockSpec<CalendarEventDataSource>(),
  MockSpec<ParseCalendarEventInteractor>(),
  MockSpec<AcceptCounterCalendarEventInteractor>(),
  MockSpec<DioClient>(),
  MockSpec<TwakeAppManager>(),
  MockSpec<FileUploader>(),
  MockSpec<SendReceiptToSenderInteractor>(),
  MockSpec<ThreadDetailController>(fallbackGenerators: fallbackGenerators),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final getEmailContentInteractor = MockGetEmailContentInteractor();
  final markAsEmailReadInteractor = MockMarkAsEmailReadInteractor();
  final markAsStarEmailInteractor = MockMarkAsStarEmailInteractor();
  final getAllIdentitiesInteractor = MockGetAllIdentitiesInteractor();
  final storeOpenedEmailInteractor = MockStoreOpenedEmailInteractor();
  final mailboxDashboardController = MockMailboxDashBoardController();
  final downloadController = MockDownloadController();
  final downloadManager = MockDownloadManager();
  final cachingManager = MockCachingManager();
  final languageCacheManager = MockLanguageCacheManager();
  final authorizationInterceptors = MockAuthorizationInterceptors();
  final dynamicUrlInterceptors = MockDynamicUrlInterceptors();
  final deleteCredentialInteractor = MockDeleteCredentialInteractor();
  final logoutOidcInteractor = MockLogoutOidcInteractor();
  final deleteAuthorityOidcInteractor = MockDeleteAuthorityOidcInteractor();
  final appToast = MockAppToast();
  final imagePaths = MockImagePaths();
  final responsiveUtils = MockResponsiveUtils();
  final uuid = MockUuid();
  final printEmailInteractor = MockPrintEmailInteractor();
  final printUtils = MockPrintUtils();
  final mockToastManager = MockToastManager();
  final mockTwakeAppManager = MockTwakeAppManager();

  late SingleEmailController singleEmailController;

  final testAccountId = AccountId(Id('123'));
  final google = Uri.parse('https://www.google.com');
  final testSession =
      Session({
        CapabilityIdentifier.jamesCalendarEvent: CalendarEventCapability(
          replySupportedLanguage: ['en', 'fr'],
        ),
      }, {}, {}, UserName('data'), google, google, google, google, State('1'));
  const testTaskId = 'taskId';

  setUpAll(() {
    Get.put<DownloadController>(downloadController);
    Get.put<MailboxDashBoardController>(mailboxDashboardController);
    Get.put<DownloadManager>(downloadManager);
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
    Get.put<ImagePaths>(imagePaths);
    Get.put<ResponsiveUtils>(responsiveUtils);
    Get.put<Uuid>(uuid);
    Get.put<PrintUtils>(printUtils);
    Get.put<ToastManager>(mockToastManager);
    Get.put<TwakeAppManager>(mockTwakeAppManager);
    Get.put<GetAllIdentitiesInteractor>(getAllIdentitiesInteractor);

    when(mailboxDashboardController.accountId).thenReturn(Rxn(testAccountId));
    ActiveAccountSourceFixtures.putShowing(testAccountId);
    when(uuid.v4()).thenReturn(testTaskId);
  });

  setUp(() {
    putAccountIdentitiesSource();
    singleEmailController = SingleEmailController(
      getEmailContentInteractor,
      markAsEmailReadInteractor,
      markAsStarEmailInteractor,
      storeOpenedEmailInteractor,
      printEmailInteractor,
    );
  });

  group('calendar event reply test:', () {
    final blobId = Id('abc123');
    final emailId = EmailId(Id('xyz123'));
    final calendarEvent = CalendarEvent();
    const locale = Locale('en', 'US');

    setUp(() {
      Get.locale = locale;
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    });

    group('accept test:', () {
      final acceptCalendarEventInteractor = MockAcceptCalendarEventInteractor();

      Future<void> replyYesToCalendarEvent() async {
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
        when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
        when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
        when(mailboxDashboardController.downloadController).thenReturn(downloadController);
        when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
        Get.put<AcceptCalendarEventInteractor>(acceptCalendarEventInteractor);
        singleEmailController.onInit();
        mailboxDashboardController.accountId.refresh();
        singleEmailController.handleSuccessViewState(
          ParseCalendarEventSuccess([
            BlobCalendarEvent(
              blobId: blobId,
              calendarEventList: [calendarEvent])]));

        singleEmailController.onCalendarEventReplyAction(EventActionType.yes, emailId);
        await untilCalled(acceptCalendarEventInteractor.execute(any, any, any, any));
      }

      test('should call execute on AcceptCalendarEventInteractor '
      'when onCalendarEventReplyAction is called on EventActionType.yes', () async {
        await replyYesToCalendarEvent();

        verify(acceptCalendarEventInteractor.execute(testAccountId, {blobId}, emailId, locale.languageCode)).called(1);
      });

      test('should accept the event in the shown account, not in my own', () async {
        ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);

        await replyYesToCalendarEvent();

        verify(acceptCalendarEventInteractor.execute(
          DelegationFixtures.bobAccountId, {blobId}, emailId, locale.languageCode,
        )).called(1);
      });
    });

    group('maybe test:', () {
      final maybeCalendarEventInteractor = MockMaybeCalendarEventInteractor();

      test('should call execute on MaybeCalendarEventInteractor '
      'when onCalendarEventReplyAction is called on EventActionType.maybe', () async {
        // arrange
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
        when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
        when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
        when(mailboxDashboardController.downloadController).thenReturn(downloadController);
        when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
        Get.put<MaybeCalendarEventInteractor>(maybeCalendarEventInteractor);
        singleEmailController.onInit();
        mailboxDashboardController.accountId.refresh();
        singleEmailController.handleSuccessViewState(
          ParseCalendarEventSuccess([
            BlobCalendarEvent(
              blobId: blobId,
              calendarEventList: [calendarEvent])]));

        // act
        singleEmailController.onCalendarEventReplyAction(EventActionType.maybe, emailId);
        await untilCalled(maybeCalendarEventInteractor.execute(any, any, any, any));

        // assert
        verify(maybeCalendarEventInteractor.execute(testAccountId, {blobId}, emailId, locale.languageCode)).called(1);
      });
    });

    group('reject test:', () {
      final rejectCalendarEventInteractor = MockRejectCalendarEventInteractor();

      test('should call execute on RejectCalendarEventInteractor '
      'when onCalendarEventReplyAction is called on EventActionType.no', () async {
        // arrange
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
        when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
        when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
        when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
        when(mailboxDashboardController.downloadController).thenReturn(downloadController);
        when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
        Get.put<RejectCalendarEventInteractor>(rejectCalendarEventInteractor);
        singleEmailController.onInit();
        mailboxDashboardController.accountId.refresh();
        singleEmailController.handleSuccessViewState(
          ParseCalendarEventSuccess([
            BlobCalendarEvent(
              blobId: blobId,
              calendarEventList: [calendarEvent])]));

        // act
        singleEmailController.onCalendarEventReplyAction(EventActionType.no, emailId);
        await untilCalled(rejectCalendarEventInteractor.execute(any, any, any, any));

        // assert
        verify(rejectCalendarEventInteractor.execute(testAccountId, {blobId}, emailId, locale.languageCode)).called(1);
      });
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('_parseCalendarEventAction method test:', () {
    final calendarEventDataSource = MockCalendarEventDataSource();
    final calendarEventRepository = CalendarEventRepositoryImpl(
      {DataSourceType.network :calendarEventDataSource},
      HtmlDataSourceImpl(
        HtmlAnalyzer(
          HtmlTransform(
            MockDioClient(),
            const HtmlEscape(),
          ),
          MockFileUploader(),
          MockUuid(),
        ),
        CacheExceptionThrower(),
      ),
    );

    setUp(() {
      Get.put(ParseCalendarEventInteractor(calendarEventRepository));
    });

    tearDown(() {
      Get.delete<ParseCalendarEventInteractor>();
    });

    test(
      'should transform all calendar event description url to a tag '
      'and all new line to <br> tag',
    () async {
      // arrange
      const eventDescription = '\nhttps://example1.com\nhttps://example2.com';
      const expectedEventDescription = '<html><head></head><body>'
        '<a href="https://example1.com" target="_blank" rel="noreferrer" style="white-space: nowrap; word-break: keep-all;">example1.com</a>'
        '<br>'
        '<a href="https://example2.com" target="_blank" rel="noreferrer" style="white-space: nowrap; word-break: keep-all;">example2.com</a>'
        '</body></html>';
      final blobId = Id('abc123');
      final calendarEvent = CalendarEvent(
        description: eventDescription,
      );
      final blobCalendarEvents = [
        BlobCalendarEvent(
          blobId: blobId,
          calendarEventList: [calendarEvent],
        ),
      ];
      when(calendarEventDataSource.parse(any, any))
        .thenAnswer((_) async => blobCalendarEvents);

      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail()));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(EmailUIAction()));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));

      singleEmailController.onInit();
      mailboxDashboardController.accountId.refresh();

      // act
      singleEmailController.parseCalendarEventAction(
        accountId: AccountFixtures.aliceAccountId,
        blobIds: {blobId},
      );
      await untilCalled(calendarEventDataSource.parse(any, any));
      await Future.delayed(Duration.zero);

      // assert
      expect(
        singleEmailController.blobCalendarEvent.value,
        BlobCalendarEvent(
          blobId: blobId,
          calendarEventList: [CalendarEvent(description: expectedEventDescription)],
        ),
      );
    });

    test('the invitation of an account shown before never reaches the opened email once another one is shown',
        () async {
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
      final bobInvitation = Completer<List<BlobCalendarEvent>>();
      when(calendarEventDataSource.parse(any, any)).thenAnswer((_) => bobInvitation.future);
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail()));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(EmailUIAction()));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      singleEmailController.onInit();
      final blobId = Id('bob-invitation');
      singleEmailController.parseCalendarEventAction(
        accountId: DelegationFixtures.bobAccountId,
        blobIds: {blobId},
      );
      await untilCalled(calendarEventDataSource.parse(any, any));

      source.show(DelegationFixtures.carolAccountId);
      bobInvitation.complete([
        BlobCalendarEvent(blobId: blobId, calendarEventList: [CalendarEvent(description: 'bob event')]),
      ]);
      await pumpEventQueue();

      expect(singleEmailController.blobCalendarEvent.value, isNull);
    });

    test(
      'should transform all calendar event description url to a tag '
      'and all new line to <br> tag '
      'and remove all xss attempt',
    () async {
      // arrange
      const eventDescription = '\nhttps://example1.com'
        '\nhttps://example2.com'
        '\n<script>alert(1)</script>'
        '\n<a href="javascript:alert(1)">href xss</a>';
      const expectedEventDescription = '<html><head></head><body>'
        '<a href="https://example1.com" target="_blank" rel="noreferrer" style="white-space: nowrap; word-break: keep-all;">example1.com</a>'
        '<br>'
        '<a href="https://example2.com" target="_blank" rel="noreferrer" style="white-space: nowrap; word-break: keep-all;">example2.com</a>'
        '<br>'
        '<br>'
        '<a>href xss</a>'
        '</body></html>';
      final blobId = Id('abc123');
      final calendarEvent = CalendarEvent(
        description: eventDescription,
      );
      final blobCalendarEvents = [
        BlobCalendarEvent(
          blobId: blobId,
          calendarEventList: [calendarEvent],
        ),
      ];
      when(calendarEventDataSource.parse(any, any))
        .thenAnswer((_) async => blobCalendarEvents);

      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail()));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(EmailUIAction()));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));

      singleEmailController.onInit();
      mailboxDashboardController.accountId.refresh();
      
      // act
      singleEmailController.parseCalendarEventAction(
        accountId: AccountFixtures.aliceAccountId,
        blobIds: {blobId},
      );
      await untilCalled(calendarEventDataSource.parse(any, any));
      await Future.delayed(Duration.zero);

      // assert
      expect(
        singleEmailController.blobCalendarEvent.value,
        BlobCalendarEvent(
          blobId: blobId,
          calendarEventList: [CalendarEvent(description: expectedEventDescription)],
        ),
      );
    });

    test(
      'should render HTML markup in calendar event description as formatted HTML',
    () async {
      // arrange
      const eventDescription = '<p>Hello <b>world</b></p>';
      final blobId = Id('abc123');
      final calendarEvent = CalendarEvent(description: eventDescription);
      final blobCalendarEvents = [
        BlobCalendarEvent(
          blobId: blobId,
          calendarEventList: [calendarEvent],
        ),
      ];
      when(calendarEventDataSource.parse(any, any))
        .thenAnswer((_) async => blobCalendarEvents);

      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail()));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(EmailUIAction()));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.accountId).thenReturn(Rxn(AccountFixtures.aliceAccountId));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));

      singleEmailController.onInit();
      mailboxDashboardController.accountId.refresh();

      // act
      singleEmailController.parseCalendarEventAction(
        accountId: AccountFixtures.aliceAccountId,
        blobIds: {blobId},
      );
      await untilCalled(calendarEventDataSource.parse(any, any));
      await Future.delayed(Duration.zero);

      // assert — HTML tags must be rendered, not escaped as visible text
      final description = singleEmailController
          .blobCalendarEvent.value?.calendarEventList.first.description ?? '';
      expect(description, contains('<p>'));
      expect(description, contains('<b>world</b>'));
      expect(description, isNot(contains('&lt;p&gt;')));
      expect(description, isNot(contains('&lt;b&gt;')));
    });
  });

  Widget makeTestableWidget({required Widget child}) {
    return GetMaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      home: Scaffold(body: child),
    );
  }

  testWidgets(
    'should show retry toast '
    'when handleFailureViewState is called with GetEmailContentFailure',
    (tester) async {
      // arrange
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail()));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(EmailUIAction()));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(imagePaths.icUndo).thenReturn(ImagePaths().icUndo);
      when(imagePaths.icClose).thenReturn(ImagePaths().icClose);
      Get.put(singleEmailController);
      final widget = makeTestableWidget(child: const _TestView());
      await tester.pumpWidget(widget);
      await tester.pump();

      // act
      singleEmailController.handleFailureViewState(GetEmailContentFailure(
        null,
        onRetry: const Stream.empty(),
      ));
      await tester.pump();

      // assert
      final captured = verify(appToast.showToastMessageWithMultipleActions(
        any,
        captureAny,
        actions: captureAnyNamed('actions'),
        textColor: anyNamed('textColor'),
        backgroundColor: anyNamed('backgroundColor'),
        infinityToast: anyNamed('infinityToast'),
      )).captured;
      expect(captured[0], AppLocalizations().unknownError);
      final actions = captured[1] as List<({String? actionName, Function? onActionClick, Widget? actionIcon})>;
      expect(actions.any((a) => a.actionName == AppLocalizations().retry), isTrue);
      expect(actions.any((a) => a.actionName == AppLocalizations().close), isTrue);

      // cleanup
      Get.delete<SingleEmailController>();
    },
  );

  group('calendar event of the shown account:', () {
    final parseCalendarEventInteractor = MockParseCalendarEventInteractor();
    final calendarBlobId = Id('calendar-blob-id');
    final calendarEmailId = EmailId(Id('calendar-email-id'));
    final calendarAttachments = [
      Attachment(blobId: calendarBlobId, type: MediaType('text', Attachment.eventCalendarSubtype)),
    ];
    // Both accounts support calendar events, so only the account passed to the parse tells them apart.
    Account calendarAccount(String name) => Account(AccountName(name), true, false, {
          CapabilityIdentifier.jamesCalendarEvent: CalendarEventCapability(replySupportedLanguage: ['en']),
        });
    final calendarSession = Session(
      {CapabilityIdentifier.jamesCalendarEvent: CalendarEventCapability(replySupportedLanguage: ['en'])},
      {
        testAccountId: calendarAccount(DelegationFixtures.aliceAddress),
        DelegationFixtures.bobAccountId: calendarAccount(DelegationFixtures.bobAddress),
      },
      {}, UserName('data'), google, google, google, google, State('1'));

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      // Registered first, so the calendar bindings the shown account gets keep these mocks.
      Get.put<ParseCalendarEventInteractor>(parseCalendarEventInteractor);
      Get.put<AcceptCalendarEventInteractor>(MockAcceptCalendarEventInteractor());
      Get.put<MaybeCalendarEventInteractor>(MockMaybeCalendarEventInteractor());
      Get.put<RejectCalendarEventInteractor>(MockRejectCalendarEventInteractor());
      Get.put<AcceptCounterCalendarEventInteractor>(MockAcceptCounterCalendarEventInteractor());
      addTearDown(() {
        CalendarEventInteractorBindings().dispose();
        Get.delete<HtmlDataSource>();
        Get.delete<HtmlDataSourceImpl>();
        // The dashboard mock is shared by the whole file: later tests must not get calendar bindings.
        when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      });
      reset(parseCalendarEventInteractor);
      when(parseCalendarEventInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(storeOpenedEmailInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail(
        id: calendarEmailId,
        headerCalendarEvent: const TextHeaderValue('calendar-event'),
      )));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.sessionCurrent).thenReturn(calendarSession);
      when(mailboxDashboardController.mapMailboxById).thenReturn({});
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(mailboxDashboardController.accountId).thenReturn(Rxn(testAccountId));
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      singleEmailController.onInit();
      mailboxDashboardController.accountId.refresh();
    });

    test('an email loaded from the server parses its calendar event in the shown account, not in my own', () {
      singleEmailController.handleSuccessViewState(GetEmailContentSuccess(
        htmlEmailContent: '',
        attachments: calendarAttachments,
        emailCurrent: Email(id: calendarEmailId),
      ));

      verify(parseCalendarEventInteractor.execute(DelegationFixtures.bobAccountId, {calendarBlobId}, any)).called(1);
      verifyNoMoreInteractions(parseCalendarEventInteractor);
    });

    test('an email loaded from the offline cache parses its calendar event in the shown account, not in my own', () {
      singleEmailController.handleSuccessViewState(GetEmailContentFromCacheSuccess(
        htmlEmailContent: '',
        attachments: calendarAttachments,
        emailCurrent: Email(id: calendarEmailId),
      ));

      verify(parseCalendarEventInteractor.execute(DelegationFixtures.bobAccountId, {calendarBlobId}, any)).called(1);
      verifyNoMoreInteractions(parseCalendarEventInteractor);
    });
  });

  void stubOpenedEmail(EmailId openedEmailId) {
    when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail(
      id: openedEmailId,
      keywords: {KeyWordIdentifier.emailSeen: true},
    )));
    when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
    when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
    when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
    when(mailboxDashboardController.mapMailboxById).thenReturn({});
    when(mailboxDashboardController.downloadController).thenReturn(downloadController);
    when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
  }

  group('email content of the shown account:', () {
    final openedEmailId = EmailId(Id('opened-email-id'));

    setUp(() {
      addTearDown(() {
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
        reset(getEmailContentInteractor);
      });
      stubOpenedEmail(openedEmailId);
    });

    testWidgets('the content of an account shown before never reaches the opened email once another one is shown',
        (tester) async {
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      final source = Get.find<ActiveAccountSource>() as FakeActiveAccountSource;
      final bobContent = StreamController<Either<Failure, Success>>();
      addTearDown(bobContent.close);
      when(getEmailContentInteractor.execute(any, any, any, any, any)).thenAnswer((_) => bobContent.stream);
      singleEmailController.onInit();
      await tester.pumpWidget(const SizedBox());
      verify(getEmailContentInteractor.execute(any, DelegationFixtures.bobAccountId, openedEmailId, any, any))
          .called(1);

      source.show(DelegationFixtures.carolAccountId);
      bobContent.add(Right(GetEmailContentSuccess(
        htmlEmailContent: 'content of bob',
        emailCurrent: Email(id: openedEmailId),
      )));
      await tester.pump();

      expect(singleEmailController.emailContents.value, isNull);
      expect(
        singleEmailController.emailLoadedViewState.value.fold((failure) => failure, (success) => success),
        isA<GetEmailContentLoading>(),
      );
    });
  });

  group('identities of the opened email:', () {
    final serverDefaultIdentity = Identity(
      id: IdentityId(Id('server-default-identity')),
      email: 'owner@example.com',
      mayDelete: false,
    );

    void answerIdentities(List<Identity> identities) {
      when(getAllIdentitiesInteractor.execute(any, any))
          .thenAnswer((_) => Stream.value(Right(GetAllIdentitiesSuccess(identities, null))));
    }

    /// Stands for the dashboard having loaded the shown account's identities.
    Future<void> loadSharedIdentities(Session session, AccountId accountId, List<Identity> identities) async {
      answerIdentities(identities);
      await Get.find<AccountIdentitiesSource>().refresh(session, accountId).last;
      clearInteractions(getAllIdentitiesInteractor);
    }

    setUp(() {
      addTearDown(() {
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
        reset(getAllIdentitiesInteractor);
        reset(getEmailContentInteractor);
      });
      stubOpenedEmail(EmailId(Id('opened-email-id')));
      reset(getAllIdentitiesInteractor);
      when(getEmailContentInteractor.execute(any, any, any, any, any)).thenAnswer((_) => const Stream.empty());
    });

    testWidgets('SHOULD NOT load the identities again WHEN the dashboard loaded only server default identities',
        (tester) async {
      await loadSharedIdentities(testSession, testAccountId, [serverDefaultIdentity]);

      singleEmailController.onInit();
      await tester.pumpWidget(const SizedBox());

      verifyNever(getAllIdentitiesInteractor.execute(any, any));
    });

    testWidgets('opens the email WHEN the account has no identity at all', (tester) async {
      answerIdentities([]);

      singleEmailController.onInit();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(tester.takeException(), isNull);
      verify(getAllIdentitiesInteractor.execute(any, any)).called(1);
    });

    testWidgets('loads the identities once for every email opened, before and after they arrive', (tester) async {
      answerIdentities([serverDefaultIdentity]);
      SingleEmailController openEmail() => SingleEmailController(
        getEmailContentInteractor,
        markAsEmailReadInteractor,
        markAsStarEmailInteractor,
        storeOpenedEmailInteractor,
        printEmailInteractor,
      )..onInit();

      singleEmailController.onInit();
      openEmail();
      await tester.pumpWidget(const SizedBox());
      openEmail();
      await tester.pump();

      verify(getAllIdentitiesInteractor.execute(any, any)).called(1);
    });

    Future<SendReceiptToSenderRequest> sendReadReceipt(WidgetTester tester, List<Identity> identities) async {
      final sendReceiptInteractor = MockSendReceiptToSenderInteractor();
      Get.put<SendReceiptToSenderInteractor>(sendReceiptInteractor);
      addTearDown(() => Get.delete<SendReceiptToSenderInteractor>());
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      final bobSession = DelegationFixtures.sessionWithBobCapabilities(
        {CapabilityIdentifier.jmapMail, CapabilityIdentifier.jmapMdn},
      );
      when(mailboxDashboardController.sessionCurrent).thenReturn(bobSession);
      await loadSharedIdentities(bobSession, DelegationFixtures.bobAccountId, identities);
      when(uuid.v1()).thenReturn('send-id');
      when(sendReceiptInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);

      singleEmailController.onInit();
      await tester.pump();
      singleEmailController.handleSendReceiptToSenderAction(recorder.context);

      verifyNever(getAllIdentitiesInteractor.execute(any, any));
      return verify(sendReceiptInteractor.execute(DelegationFixtures.bobAccountId, captureAny))
          .captured
          .single as SendReceiptToSenderRequest;
    }

    testWidgets('sends the read receipt from the server default identity WHEN the dashboard loaded only those',
        (tester) async {
      final request = await sendReadReceipt(tester, [serverDefaultIdentity]);

      expect(request.identityId, serverDefaultIdentity.id);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('sends the read receipt from the editable identity WHEN the dashboard loaded both kinds',
        (tester) async {
      final editableIdentity = Identity(
        id: IdentityId(Id('editable-identity')),
        email: 'alias@example.com',
        mayDelete: true,
      );

      final request = await sendReadReceipt(tester, [serverDefaultIdentity, editableIdentity]);

      expect(request.identityId, editableIdentity.id,
          reason: 'the From picker list still wins whenever it is not empty');
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('sends the read receipt of a team mailbox email from its identity, a server default one',
        (tester) async {
      final teamMailboxId = MailboxId(Id('team-mailbox-id'));
      final editableIdentity = Identity(
        id: IdentityId(Id('editable-identity')),
        email: 'alias@example.com',
        mayDelete: true,
      );
      final teamIdentity = Identity(
        id: IdentityId(Id('team-identity')),
        email: 'team@example.com',
        mayDelete: false,
      );
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(PresentationEmail(
        id: EmailId(Id('opened-email-id')),
        keywords: {KeyWordIdentifier.emailSeen: true},
        mailboxIds: {teamMailboxId: true},
      )));
      when(mailboxDashboardController.mapMailboxById).thenReturn({
        teamMailboxId: PresentationMailbox(
          teamMailboxId,
          namespace: Namespace('Delegated[team@example.com]'),
        ),
      });

      final request = await sendReadReceipt(tester, [serverDefaultIdentity, editableIdentity, teamIdentity]);

      expect(request.identityId, teamIdentity.id);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('SHOULD NOT send a read receipt from the previous account identity WHEN it arrives after a switch',
        (tester) async {
      final sendReceiptInteractor = MockSendReceiptToSenderInteractor();
      Get.put<SendReceiptToSenderInteractor>(sendReceiptInteractor);
      addTearDown(() => Get.delete<SendReceiptToSenderInteractor>());
      when(mailboxDashboardController.sessionCurrent).thenReturn(DelegationFixtures.sessionWithBobCapabilities(
        {CapabilityIdentifier.jmapMail, CapabilityIdentifier.jmapMdn},
        myExtraCapabilities: {CapabilityIdentifier.jmapMdn},
      ));
      final aliceIdentities = StreamController<Either<Failure, Success>>();
      when(getAllIdentitiesInteractor.execute(any, DelegationFixtures.aliceAccountId))
          .thenAnswer((_) => aliceIdentities.stream);
      when(uuid.v1()).thenReturn('send-id');
      when(sendReceiptInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.aliceAccountId);
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);

      singleEmailController.onInit();
      await tester.pump();
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      aliceIdentities.add(Right(GetAllIdentitiesSuccess([serverDefaultIdentity], null)));
      await aliceIdentities.close();
      await tester.pump();
      singleEmailController.handleSendReceiptToSenderAction(recorder.context);

      verifyNever(sendReceiptInteractor.execute(any, any));
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('read receipt of the shown account:', () {
    setUp(() {
      // Stands for a binding an earlier account with MDN registered, which outlives the switch.
      Get.put<SendReceiptToSenderInteractor>(MockSendReceiptToSenderInteractor());
      addTearDown(() {
        Get.delete<SendReceiptToSenderInteractor>();
        when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
      });
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
    });

    test('SHOULD NOT send a read receipt while the shown account has no MDN, even though mine has', () {
      when(mailboxDashboardController.sessionCurrent).thenReturn(DelegationFixtures.sessionWithBobCapabilities(
        {CapabilityIdentifier.jmapMail},
        myExtraCapabilities: {CapabilityIdentifier.jmapMdn},
      ));

      singleEmailController.onInit();

      expect(singleEmailController.isSendReceiptToSenderAvailable, isFalse);
    });

    test('sends a read receipt while the shown account has MDN', () {
      when(mailboxDashboardController.sessionCurrent).thenReturn(DelegationFixtures.sessionWithBobCapabilities(
        {CapabilityIdentifier.jmapMail, CapabilityIdentifier.jmapMdn},
      ));

      singleEmailController.onInit();

      expect(singleEmailController.isSendReceiptToSenderAvailable, isTrue);
    });
  });

  group('reopening an email:', () {
    final emailId = EmailId(Id('newsletter'));
    final inboxId = MailboxId(Id('inbox'));
    final listEmail = PresentationEmail(
      id: emailId,
      keywords: {KeyWordIdentifier.emailSeen: true, KeyWordIdentifier.emailFlagged: true},
      mailboxIds: {inboxId: true},
    );
    final cachedEmail = Email(id: emailId, keywords: {}, mailboxIds: {MailboxId(Id('archive')): true});
    late ProviderContainer container;

    EmailLoadedCache emailLoadedCache() => container.read(emailLoadedCacheProvider);

    Email? loadedEmailPassed() => verify(getEmailContentInteractor.execute(
      any, testAccountId, emailId, any, any,
      loadedEmail: captureAnyNamed('loadedEmail'),
    )).captured.single as Email?;

    SingleEmailController newEmailController() => SingleEmailController(
      getEmailContentInteractor,
      markAsEmailReadInteractor,
      markAsStarEmailInteractor,
      storeOpenedEmailInteractor,
      printEmailInteractor,
      currentEmailId: emailId,
    );

    // The controller reaches the cache through the provider scope above the app.
    Future<void> openEmail(WidgetTester tester) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const GetMaterialApp(
          localizationsDelegates: [AppLocalizationsDelegate()],
          home: SizedBox(),
        ),
      ));
      singleEmailController.onInit();
      await tester.pump();
    }

    void sendReceiptFrom(AccountId accountId) => singleEmailController.handleSuccessViewState(
      SendReceiptToSenderSuccess(
        MDN(
          forEmailId: emailId,
          disposition: Disposition(ActionMode.manual, SendingMode.manually, DispositionType.displayed),
        ),
        accountId,
      ),
    );

    setUp(() {
      // The loaded-email cache is filled on web only.
      PlatformInfo.isTestingForWeb = true;
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
      container = ProviderContainer();
      addTearDown(container.dispose);
      final threadDetailController = MockThreadDetailController();
      when(threadDetailController.currentEmailLoaded).thenReturn(Rxn<EmailLoaded>());
      when(threadDetailController.emailIdsPresentation).thenReturn(RxMap<EmailId, PresentationEmail?>({emailId: listEmail}));
      Get.put<ThreadDetailController>(threadDetailController);
      addTearDown(() => Get.delete<ThreadDetailController>());
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
      when(mailboxDashboardController.mapMailboxById).thenReturn({});
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail'))).thenAnswer((_) => const Stream.empty());
      singleEmailController = newEmailController();
      clearInteractions(getEmailContentInteractor);
    });

    testWidgets('transforms the email loaded before instead of fetching it again', (tester) async {
      emailLoadedCache().put(testAccountId, emailId, cachedEmail);

      await openEmail(tester);

      expect(loadedEmailPassed()?.id, emailId);
    });

    testWidgets('passes the keywords and mailboxes of the list email, not the cached ones', (tester) async {
      emailLoadedCache().put(testAccountId, emailId, cachedEmail);

      await openEmail(tester);

      final loadedEmail = loadedEmailPassed();
      expect(loadedEmail?.keywords, listEmail.keywords);
      expect(loadedEmail?.mailboxIds, {inboxId: true});
    });

    testWidgets('keeps a sent read receipt the list email does not know yet', (tester) async {
      emailLoadedCache().put(
        testAccountId,
        emailId,
        Email(id: emailId, keywords: {KeyWordIdentifier.mdnSent: true}),
      );

      await openEmail(tester);

      expect(loadedEmailPassed()?.keywords, {...listEmail.keywords!, KeyWordIdentifier.mdnSent: true});
    });

    testWidgets('keeps the cached keywords when the list email has none', (tester) async {
      final threadDetailController = Get.find<ThreadDetailController>();
      when(threadDetailController.emailIdsPresentation)
        .thenReturn(RxMap<EmailId, PresentationEmail?>({emailId: PresentationEmail(id: emailId, mailboxIds: {inboxId: true})}));
      emailLoadedCache().put(
        testAccountId,
        emailId,
        Email(id: emailId, keywords: {KeyWordIdentifier.emailSeen: true}),
      );

      await openEmail(tester);

      expect(loadedEmailPassed()?.keywords, {KeyWordIdentifier.emailSeen: true});
    });

    testWidgets('SHOULD NOT cache the email on mobile, which stores opened emails instead', (tester) async {
      PlatformInfo.isTestingForWeb = false;
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(listEmail));
      when(storeOpenedEmailInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail')))
        .thenAnswer((_) => Stream.value(Right(GetEmailContentSuccess(
          htmlEmailContent: '<p>body</p>',
          emailCurrent: Email(id: emailId),
        ))));

      await openEmail(tester);

      expect(emailLoadedCache().get(testAccountId, emailId), isNull);
      verify(storeOpenedEmailInteractor.execute(any, testAccountId, any)).called(1);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('fetches the email when nothing was loaded before', (tester) async {
      await openEmail(tester);

      expect(loadedEmailPassed(), isNull);
    });

    testWidgets('SHOULD NOT reuse the email cached for another account', (tester) async {
      emailLoadedCache().put(DelegationFixtures.bobAccountId, emailId, cachedEmail);

      await openEmail(tester);

      expect(loadedEmailPassed(), isNull);
    });

    testWidgets('caches the email fetched with its body, not the transformed HTML', (tester) async {
      final fetchedEmail = Email(id: emailId, preview: 'fetched');
      when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail')))
        .thenAnswer((_) => Stream.value(Right(GetEmailContentSuccess(
          htmlEmailContent: '<img src="data:image/png;base64,AAAA">',
          emailCurrent: fetchedEmail,
        ))));

      await openEmail(tester);

      expect(emailLoadedCache().get(testAccountId, emailId), fetchedEmail);
      expect(singleEmailController.emailContents.value, '<img src="data:image/png;base64,AAAA">');
    });

    testWidgets('fetches the email again after a read receipt was sent for it', (tester) async {
      emailLoadedCache().put(testAccountId, emailId, cachedEmail);
      await openEmail(tester);
      clearInteractions(getEmailContentInteractor);

      sendReceiptFrom(testAccountId);
      singleEmailController = newEmailController()..onInit();
      await tester.pump();

      expect(loadedEmailPassed(), isNull);
      expect(emailLoadedCache().get(testAccountId, emailId), isNull);
    });

    testWidgets('SHOULD NOT drop the cached email for a receipt sent from the account shown before', (tester) async {
      emailLoadedCache().put(testAccountId, emailId, cachedEmail);
      await openEmail(tester);

      sendReceiptFrom(DelegationFixtures.bobAccountId);

      expect(emailLoadedCache().get(testAccountId, emailId), isNotNull);
    });

    testWidgets('reopens the email fetched before its view closed without fetching it again', (tester) async {
      final fetchedEmail = Email(id: emailId, preview: 'fetched');
      when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail')))
        .thenAnswer((_) => Stream.value(Right(GetEmailContentSuccess(
          htmlEmailContent: '<p>body</p>',
          emailCurrent: fetchedEmail,
        ))));
      await openEmail(tester);
      singleEmailController.onClose();
      clearInteractions(getEmailContentInteractor);

      singleEmailController = newEmailController()..onInit();
      await tester.pump();

      expect(loadedEmailPassed()?.preview, 'fetched');
    });

    group('a load that ends after a read receipt was sent for its email', () {
      final emailAskingReceipt = Email(
        id: emailId,
        keywords: {},
        headers: {EmailHeader(EmailProperty.headerMdnKey, 'sender@example.com')},
      );
      late StreamController<Either<Failure, Success>> pendingLoad;

      Finder receiptDialogTitle(WidgetTester tester) => find.text(
        AppLocalizations.of(tester.element(find.byType(SizedBox).first)).titleReadReceiptRequestNotificationMessage);

      setUp(() {
        pendingLoad = StreamController<Either<Failure, Success>>();
        addTearDown(pendingLoad.close);
        when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(listEmail));
        when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail')))
          .thenAnswer((_) => pendingLoad.stream);
      });

      Future<void> endLoad(WidgetTester tester, Email email) async {
        pendingLoad.add(Right(GetEmailContentSuccess(htmlEmailContent: '<p>body</p>', emailCurrent: email)));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      void sendReceipt() => sendReceiptFrom(testAccountId);

      testWidgets('asks for the receipt when none was sent', (tester) async {
        await openEmail(tester);

        await endLoad(tester, emailAskingReceipt);

        expect(receiptDialogTitle(tester), findsOneWidget);
      });

      testWidgets('SHOULD NOT cache the copy without \$MDNSent nor ask for the receipt again', (tester) async {
        await openEmail(tester);
        sendReceipt();

        await endLoad(tester, emailAskingReceipt);

        expect(emailLoadedCache().get(testAccountId, emailId), isNull);
        expect(receiptDialogTitle(tester), findsNothing);
      });

      testWidgets('on mobile, asks for the receipt when none was sent', (tester) async {
        PlatformInfo.isTestingForWeb = false;
        when(storeOpenedEmailInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
        await openEmail(tester);

        await endLoad(tester, emailAskingReceipt);

        expect(receiptDialogTitle(tester), findsOneWidget);
        expect(emailLoadedCache().get(testAccountId, emailId), isNull);
      }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

      testWidgets('on mobile, SHOULD NOT ask again for a receipt sent while the email loaded from the server', (tester) async {
        PlatformInfo.isTestingForWeb = false;
        when(storeOpenedEmailInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
        await openEmail(tester);
        sendReceipt();

        await endLoad(tester, emailAskingReceipt);

        expect(receiptDialogTitle(tester), findsNothing);
        expect(emailLoadedCache().get(testAccountId, emailId), isNull);
      }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

      testWidgets('caches the copy the server marked with \$MDNSent', (tester) async {
        final emailWithMdnSent = emailAskingReceipt.updatedEmail(newKeywords: {KeyWordIdentifier.mdnSent: true});
        await openEmail(tester);
        sendReceipt();

        await endLoad(tester, emailWithMdnSent);

        expect(emailLoadedCache().get(testAccountId, emailId), emailWithMdnSent);
      });
    });

    group('a load that ends late', () {
      late StreamController<Either<Failure, Success>> pendingLoad;

      setUp(() {
        pendingLoad = StreamController<Either<Failure, Success>>();
        addTearDown(pendingLoad.close);
        when(getEmailContentInteractor.execute(any, any, any, any, any, loadedEmail: anyNamed('loadedEmail')))
          .thenAnswer((_) => pendingLoad.stream);
      });

      Future<void> endLoad(WidgetTester tester, Email email) async {
        pendingLoad.add(Right(GetEmailContentSuccess(htmlEmailContent: '<p>body</p>', emailCurrent: email)));
        await tester.pump();
      }

      testWidgets('SHOULD NOT cache anything when the load fails, and keeps the email cached before', (tester) async {
        final otherEmailId = EmailId(Id('other'));
        final otherEmail = Email(id: otherEmailId, preview: 'other');
        emailLoadedCache().put(testAccountId, otherEmailId, otherEmail);
        await openEmail(tester);

        pendingLoad.add(Left(GetEmailContentFailure(Exception('network'))));
        await tester.pump();
        await tester.pump(const Duration(seconds: 4));

        expect(emailLoadedCache().get(testAccountId, emailId), isNull);
        expect(emailLoadedCache().get(testAccountId, otherEmailId), otherEmail);
      });

      testWidgets('SHOULD NOT cache an email other than the shown one', (tester) async {
        final otherEmailId = EmailId(Id('other'));
        await openEmail(tester);

        await endLoad(tester, Email(id: otherEmailId, preview: 'other'));

        expect(emailLoadedCache().get(testAccountId, otherEmailId), isNull);
      });
    });
  });

  group('quick rule filter:', () {
    setUp(() {
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
    });

    testWidgets('quickCreatingRule creates the rule in my own account while it is shown', (tester) async {
      singleEmailController.onInit();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);
      // quickCreatingRule and the rule creation each close what opened them first.
      unawaited(Get.to(() => const SizedBox.shrink()));
      unawaited(Get.to(() => const SizedBox.shrink()));
      await tester.pumpAndSettle();

      singleEmailController.quickCreatingRule(EmailAddress('Carol', DelegationFixtures.carolAddress));
      await tester.pumpAndSettle();

      expect((recorder.arguments as RulesFilterCreatorArguments).accountId, testAccountId);
    });

    testWidgets('the quick rule of the email address dialog is created in my own account while it is shown',
        (tester) async {
      singleEmailController.onInit();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);

      singleEmailController.openEmailAddressDialog(EmailAddress('Carol', DelegationFixtures.carolAddress));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizations.of(recorder.context).quickCreatingRule));
      await tester.pumpAndSettle();

      expect((recorder.arguments as RulesFilterCreatorArguments).accountId, testAccountId);
    });

    testWidgets('the email address dialog has no quick rule while a delegated account is shown',
        (tester) async {
      ActiveAccountSourceFixtures.putForThisTest(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );
      singleEmailController.onInit();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);
      final localizations = AppLocalizations.of(recorder.context);

      singleEmailController.openEmailAddressDialog(EmailAddress('Carol', DelegationFixtures.carolAddress));
      await tester.pumpAndSettle();

      expect(find.text(localizations.compose_email), findsOneWidget);
      expect(find.text(localizations.quickCreatingRule), findsNothing);
    });

    testWidgets('the email address bottom sheet has no quick rule while a delegated account is shown',
        (tester) async {
      when(responsiveUtils.isScreenWithShortestSide(any)).thenReturn(true);
      addTearDown(() => when(responsiveUtils.isScreenWithShortestSide(any)).thenReturn(false));
      ActiveAccountSourceFixtures.putForThisTest(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );
      singleEmailController.onInit();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);
      final localizations = AppLocalizations.of(recorder.context);

      singleEmailController.openEmailAddressDialog(EmailAddress('Carol', DelegationFixtures.carolAddress));
      await tester.pumpAndSettle();

      expect(find.byType(EmailAddressBottomSheetBuilder), findsOneWidget);
      expect(find.text(localizations.compose_email), findsOneWidget);
      expect(find.text(localizations.quickCreatingRule), findsNothing);
    });
  });

  // Without a widget context the status is unknown, so an email with dr fails closed.
  group('actions on a restricted email:', () {
    final restrictedEmail = PresentationEmail(
      id: EmailId(Id('restricted')),
      keywords: {KeyWordIdentifier('dr'): true},
    );
    final ordinaryEmail = PresentationEmail(
      id: EmailId(Id('ordinary')),
      keywords: {KeyWordIdentifier.emailSeen: true},
    );
    final session = Session(
      {},
      {testAccountId: Account(AccountName('alice'), true, false, {})},
      {},
      UserName('alice'),
      google,
      google,
      google,
      google,
      State('1'),
    );

    final composerManager = MockComposerManager();

    setUp(() {
      PlatformInfo.isTestingForWeb = true;
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
      when(mailboxDashboardController.composerManager).thenReturn(composerManager);
      when(mailboxDashboardController.twakeAppManager).thenReturn(mockTwakeAppManager);
      clearInteractions(composerManager);
      when(mailboxDashboardController.sessionCurrent).thenReturn(session);
      singleEmailController.currentEmailLoaded.value = EmailLoaded(
        htmlContent: '<p>content</p>',
        attachments: const [],
        inlineImages: const [],
      );
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      singleEmailController.onInit();
      clearInteractions(printEmailInteractor);
    });

    for (final action in [EmailActionType.forward, EmailActionType.editAsNewEmail]) {
      test('$action does not open the composer for a restricted email', () {
        singleEmailController.handleEmailAction(restrictedEmail, action);
        singleEmailController.pressEmailAction(action, restrictedEmail);

        verifyNever(composerManager.addComposer(any));
      });
    }

    test('printAll does not print a restricted email', () {
      singleEmailController.handleEmailAction(restrictedEmail, EmailActionType.printAll);

      verifyNever(printEmailInteractor.execute(any));
    });

    test('forward still opens the composer for an email without dr', () {
      singleEmailController.pressEmailAction(EmailActionType.forward, ordinaryEmail);

      verify(composerManager.addComposer(any)).called(1);
    });

    test('reply still opens the composer for a restricted email', () {
      singleEmailController.handleEmailAction(restrictedEmail, EmailActionType.reply);

      verify(composerManager.addComposer(any)).called(1);
    });
  });

  group('PDF preview of an attachment:', () {
    final emailId = EmailId(Id('opened'));
    final pdfAttachment = Attachment(blobId: Id('pdf-blob'), name: 'report.pdf', type: MediaType('application', 'pdf'));

    Future<bool> printableWith(WidgetTester tester, WatchIsPrintable watchIsPrintable, RestrictedDistributionStatus status) async {
      late bool printable;
      await tester.pumpWidget(ProviderScope(
        overrides: [restrictedDistributionStatusProvider.overrideWithValue(status)],
        child: Consumer(builder: (_, ref, _) {
          printable = watchIsPrintable(ref);
          return const SizedBox.shrink();
        }),
      ));
      return printable;
    }

    Future<WatchIsPrintable> openPdfPreviewOf(WidgetTester tester, PresentationEmail email) async {
      final threadDetailController = MockThreadDetailController();
      when(threadDetailController.currentEmailLoaded).thenReturn(Rxn<EmailLoaded>());
      when(threadDetailController.emailIdsPresentation).thenReturn(RxMap<EmailId, PresentationEmail?>({emailId: email}));
      Get.put<ThreadDetailController>(threadDetailController);
      addTearDown(() => Get.delete<ThreadDetailController>());
      final controller = SingleEmailController(
        getEmailContentInteractor,
        markAsEmailReadInteractor,
        markAsStarEmailInteractor,
        storeOpenedEmailInteractor,
        printEmailInteractor,
        currentEmailId: emailId,
      )..onInit();
      await tester.pumpWidget(WidgetFixtures.makeTestableWidget(child: const Text('email view')));
      await tester.pump();
      controller.handleViewAttachmentAction(tester.element(find.text('email view')), pdfAttachment);
      await tester.pump();
      return tester.widget<PDFViewer>(find.byType(PDFViewer)).watchIsPrintable!;
    }

    setUp(() {
      PlatformInfo.isTestingForWeb = true;
      addTearDown(() => PlatformInfo.isTestingForWeb = false);
      Get.put<DeviceInfoPlugin>(_PendingDeviceInfoPlugin());
      addTearDown(() => Get.delete<DeviceInfoPlugin>());
      when(mailboxDashboardController.downloadController).thenReturn(downloadController);
      when(mailboxDashboardController.activeAccountId).thenReturn(testAccountId);
      when(mailboxDashboardController.sessionCurrent).thenReturn(testSession);
      when(mailboxDashboardController.ownerEmailAddress).thenReturn('');
      when(downloadController.dynamicUrlInterceptors).thenReturn(dynamicUrlInterceptors);
      when(downloadController.imagePaths).thenReturn(imagePaths);
      when(downloadController.printUtils).thenReturn(printUtils);
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(mailboxDashboardController.selectedEmail).thenReturn(Rxn(null));
      when(mailboxDashboardController.emailUIAction).thenReturn(Rxn(null));
      when(mailboxDashboardController.viewState).thenReturn(Rx(Right(UIState.idle)));
    });

    testWidgets('should follow the status for an email with dr', (tester) async {
      final watchIsPrintable = await openPdfPreviewOf(
        tester,
        PresentationEmail(id: emailId, keywords: {KeyWordIdentifier('dr'): true}),
      );

      expect(await printableWith(tester, watchIsPrintable, RestrictedDistributionStatus.on), isFalse);
      expect(await printableWith(tester, watchIsPrintable, RestrictedDistributionStatus.unknown), isFalse);
      expect(await printableWith(tester, watchIsPrintable, RestrictedDistributionStatus.off), isTrue);
    });

    testWidgets('should stay printable for an email without dr', (tester) async {
      final watchIsPrintable = await openPdfPreviewOf(tester, PresentationEmail(id: emailId));

      expect(await printableWith(tester, watchIsPrintable, RestrictedDistributionStatus.on), isTrue);
    });
  });
}

class _PendingDeviceInfoPlugin implements DeviceInfoPlugin {
  @override
  Future<BaseDeviceInfo> get deviceInfo => Completer<BaseDeviceInfo>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestView extends GetWidget<SingleEmailController> {
  const _TestView();

  @override
  Widget build(BuildContext context) {
    return const SizedBox();
  }
}