import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:mockito/mockito.dart';
import 'package:model/extensions/mailbox_extension.dart';
import 'package:rxdart/subjects.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource/last_shown_account_store_impl.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/last_shown_account_providers.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/create_default_mailbox_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree_builder.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/app_toast_provider.dart' show appToastProvider;
import 'package:tmail_ui_user/main/providers/cozy/inside_cozy_provider.dart';

import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/mailbox_fixtures.dart';
import 'mailbox_dashboard_controller_test_harness.dart';

final _inbox = MailboxFixtures.inboxMailbox.toPresentationMailbox();

/// The folders read from the cache, then the server answer.
Stream<Either<Failure, Success>> _cachedFoldersThen(Either<Failure, Success> serverAnswer) async* {
  await Future<void>(() {});
  yield Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('cached')));
  yield serverAnswer;
}

void main() {
  setUpMailboxDashboardControllerTest();

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async => call.method == 'getNotificationAppLaunchDetails' ? {'notificationLaunchedApp': false} : null,
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), null));
    dotenv.testLoad(mergeWith: {'APP_GRID_AVAILABLE': 'unsupported'});
    when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
    when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
    when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
    when(uuid.v1()).thenReturn('default-folder-id');
    when(createDefaultMailboxInteractor.execute(any, any, any))
        .thenAnswer((_) => Stream.value(Left(CreateDefaultMailboxFailure(null))));
    Get.replace(mailboxDashboardController);
    mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
    ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId);
    SharedPreferences.setMockInitialValues({});
  });

  /// A mobile launch: the session is read, then the folders load.
  Future<void> launch(WidgetTester tester) async {
    final store = LastShownAccountStoreImpl(await SharedPreferences.getInstance());
    final container = ProviderContainer(overrides: [
      appToastProvider.overrideWithValue(appToast),
      insideCozyProvider.overrideWith((ref) async => false),
      lastShownAccountStoreProvider.overrideWithValue(store),
    ]);
    addTearDown(container.dispose);
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const GetMaterialApp(
        locale: LocalizationService.defaultLocale,
        supportedLocales: LocalizationService.supportedLocales,
        localizationsDelegates: [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: SizedBox(),
      ),
    ));
    addTearDown(() => Get.routing.current = '');
    await tester.pumpAndSettle();
    mailboxController = newMailboxController(mailboxTreeBuilder: TreeBuilder())..onInit();
    mailboxDashboardController.routerParameters.value = {};
    await tester.pumpAndSettle();
  }

  testWidgets('opens the Inbox when the server confirms the cached folders', (tester) async {
    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('server'))),
        ));

    await launch(tester);

    expect(mailboxDashboardController.selectedMailbox.value?.id, _inbox.id);
  });

  testWidgets('opens the cached Inbox when Mailbox/get fails after the cached folders', (tester) async {
    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Left(GetAllMailboxFailure(const SocketError())),
        ));

    await launch(tester);

    // The folder tree comes from the cache: the Inbox is known.
    expect(mailboxController.defaultMailboxTree.value.mapPresentationMailboxByRole.keys,
        contains(_inbox.role));
    // The email list loads only once a mailbox is selected.
    expect(mailboxDashboardController.selectedMailbox.value?.id, _inbox.id);
  });

  testWidgets('reloads the email list once Retry loads the folders after the failure', (tester) async {
    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Left(GetAllMailboxFailure(const SocketError())),
        ));
    await launch(tester);
    final actions = <EmailUIAction>[];
    final worker = ever(mailboxDashboardController.emailUIAction, (action) {
      if (action != null) actions.add(action);
    });
    addTearDown(worker.dispose);

    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('server'))),
        ));
    await mailboxController.refreshAllMailbox();
    await tester.pumpAndSettle();

    expect(actions.whereType<RefreshAllEmailAction>(), hasLength(1));
  });

  testWidgets('keeps the sending queue open when a later folder load fails', (tester) async {
    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('server'))),
        ));
    await launch(tester);
    mailboxDashboardController.setSelectedMailbox(null);
    mailboxDashboardController.dispatchRoute(DashboardRoutes.sendingQueue);

    when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
          Left(GetAllMailboxFailure(const SocketError())),
        ));
    await mailboxController.refreshAllMailbox();
    await tester.pumpAndSettle();

    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.sendingQueue);
    expect(mailboxDashboardController.selectedMailbox.value, isNull);
  });
}
