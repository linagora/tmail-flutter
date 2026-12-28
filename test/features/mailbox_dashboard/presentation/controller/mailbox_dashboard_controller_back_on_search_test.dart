import 'dart:io';

import 'package:back_button_interceptor/back_button_interceptor.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:rxdart/subjects.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/state/get_all_recent_search_latest_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/features/search/email/presentation/notifier/search_email_presentation_notifier.dart';
import 'package:tmail_ui_user/features/search/email/presentation/search_email_controller.dart';
import 'package:tmail_ui_user/features/search/email/presentation/search_email_view.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_more_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';

import 'mailbox_dashboard_controller_test.mocks.dart';
import 'mailbox_dashboard_controller_test_harness.dart';

typedef _BackResult = ({
  List<String> errors,
  bool appSentToBackground,
  DashboardRoutes route,
  bool searchOpen,
});

const _searchClosed = (
  appSentToBackground: false,
  route: DashboardRoutes.thread,
  searchOpen: false,
);

const _searchKept = (
  appSentToBackground: false,
  route: DashboardRoutes.searchEmail,
  searchOpen: true,
);

/// Gives `Uri.base` a web origin on the VM, where it is the current directory.
class _WebOrigin extends Fake implements Directory {
  @override
  Uri get uri => Uri.parse('https://mail.example.com/');
}

void main() {
  final platformCalls = <String>[];
  final interceptorErrors = <String>[];

  setUpMailboxDashboardControllerTest();

  setUp(() {
    final defaultErrorProcessing = BackButtonInterceptor.errorProcessing;
    BackButtonInterceptor.errorProcessing =
        (error, _) => interceptorErrors.add('$error');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call.method);
      return null;
    });
    addTearDown(() async {
      await Get.delete<SearchEmailController>();
      await Get.delete<ThreadController>();
      BackButtonInterceptor.errorProcessing = defaultErrorProcessing;
      BackButtonInterceptor.removeAll();
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      platformCalls.clear();
      interceptorErrors.clear();
    });

    dotenv.testLoad();
    Get.replace<ResponsiveUtils>(ResponsiveUtils());
    when(getAllRecentSearchLatestInteractor.execute(any, any,
            limit: anyNamed('limit'), pattern: anyNamed('pattern')))
        .thenAnswer((_) async => Right(GetAllRecentSearchLatestSuccess(const [])));
    when(emailReceiveManager.pendingSharedFileInfo)
        .thenAnswer((_) => BehaviorSubject.seeded([]));
    when(downloadController.downloadUIAction)
        .thenAnswer((_) => Rxn(DownloadUIAction.idle));
    when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
    Get.put<SearchEmailInteractor>(searchEmailInteractor);
    Get.put<SearchMoreEmailInteractor>(searchMoreEmailInteractor);
  });

  Future<void> openSearch(WidgetTester tester) async {
    Get.put(mailboxDashboardController);
    Get.put(ThreadController(
      MockGetEmailsInMailboxInteractor(),
      refreshChangesEmailsInMailboxInteractor,
      loadMoreEmailsInMailboxInteractor,
      getEmailByIdInteractor,
      cleanAndGetEmailsInMailboxInteractor,
    ));
    Get.put(SearchEmailController(
      quickSearchEmailInteractor,
      saveRecentSearchInteractor,
      getAllRecentSearchLatestInteractor,
    ));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: appProviderContainer,
      child: GetMaterialApp(
        locale: LocalizationService.defaultLocale,
        supportedLocales: LocalizationService.supportedLocales,
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: AppRoutes.dashboard,
        getPages: [
          GetPage(
            name: AppRoutes.dashboard,
            page: () => const SearchEmailView(),
          ),
        ],
      ),
    ));
    await tester.pump();
    mailboxDashboardController.dispatchRoute(DashboardRoutes.searchEmail);
    await tester.pump();
    platformCalls.clear();
  }

  /// Runs [action], then unmounts the view so its pending work ends in the test.
  Future<_BackResult> resultOf(
    WidgetTester tester,
    AsyncCallback action,
  ) async {
    await action();
    final uncaughtError = tester.takeException();
    final result = (
      errors: [...interceptorErrors, if (uncaughtError != null) '$uncaughtError'],
      appSentToBackground: platformCalls.contains('SystemNavigator.pop'),
      route: mailboxDashboardController.dashboardRoute.value,
      searchOpen: Get.isRegistered<SearchEmailController>(),
    );
    await tester.pumpWidget(const SizedBox());
    return result;
  }

  void expectResult(
    _BackResult actual,
    ({bool appSentToBackground, DashboardRoutes route, bool searchOpen}) expected,
  ) {
    expect(actual.errors, isEmpty);
    expect(
      (
        appSentToBackground: actual.appSentToBackground,
        route: actual.route,
        searchOpen: actual.searchOpen,
      ),
      expected,
    );
  }

  group('System Back on the search screen', () {
    testWidgets(
      'SHOULD close the search and keep the app open on Android',
      (tester) async {
        await openSearch(tester);

        expectResult(
          await resultOf(tester, BackButtonInterceptor.popRoute),
          _searchClosed,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'SHOULD only cancel the selection on Android WHEN a result is selected',
      (tester) async {
        await openSearch(tester);
        appProviderContainer
            .read(searchEmailPresentationProvider.notifier)
            .setResultSearches([
          PresentationEmail(
            id: EmailId(Id('email-1')),
            selectMode: SelectMode.ACTIVE,
          ),
        ]);

        final result = await resultOf(tester, BackButtonInterceptor.popRoute);

        expectResult(result, _searchKept);
        expect(
          appProviderContainer
              .read(searchEmailPresentationProvider)
              .listResultSearch
              .map((email) => email.selectMode),
          [SelectMode.INACTIVE],
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'SHOULD close the search without error on web',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        await openSearch(tester);

        expectResult(
          await resultOf(
            tester,
            () => IOOverrides.runZoned(
              BackButtonInterceptor.popRoute,
              getCurrentDirectory: _WebOrigin.new,
            ),
          ),
          _searchClosed,
        );
      },
    );

    testWidgets(
      'SHOULD do nothing on web WHEN the search controller is not registered',
      (tester) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        await openSearch(tester);
        await Get.delete<SearchEmailController>();
        await tester.pumpWidget(const SizedBox());

        final handled = mailboxDashboardController.onBackButtonInterceptor(
          false,
          RouteInfo(),
        );

        expect(handled, isTrue);
        expect(
          mailboxDashboardController.dashboardRoute.value,
          DashboardRoutes.searchEmail,
        );
      },
    );
  });

  testWidgets(
    'Back arrow SHOULD close the search',
    (tester) async {
      await openSearch(tester);

      expectResult(
        await resultOf(
          tester,
          () => tester.tap(find.byKey(const Key('search_email_back_button'))),
        ),
        _searchClosed,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
