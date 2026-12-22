import 'dart:async';

import 'package:core/presentation/views/toast/tmail_toast.dart';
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

/// The device goes back online each time the returned controller emits.
StreamController<void> _stubBackOnline() {
  final online = StreamController<void>.broadcast();
  addTearDown(online.close);
  when(networkConnectionController.internetRestored).thenAnswer((_) => online.stream);
  return online;
}

/// A folder load that counts how many times it was retried.
class _CountedReload {
  _CountedReload({this.answers = true});

  /// False keeps every reload running, as a slow server would.
  final bool answers;
  int count = 0;

  late final Stream<Either<Failure, Success>> stream = Stream.multi((controller) {
    count++;
    if (!answers) return;
    controller
      ..add(Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('server'))))
      ..close();
  });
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

  final failureMessages = {
    'there is no internet connection when Mailbox/get fails offline':
        (exception: const NoNetworkError(), message: 'No internet connection'),
    'the connection failed when Mailbox/get cannot reach the server':
        (exception: const ConnectionError(), message: 'Connection error'),
  };
  failureMessages.forEach((reason, failure) {
    testWidgets('says $reason', (tester) async {
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(failure.exception)),
          ));

      await launch(tester);

      verify(appToast.showToastMessageWithMultipleActions(
        any,
        failure.message,
        actions: anyNamed('actions'),
        backgroundColor: anyNamed('backgroundColor'),
        textColor: anyNamed('textColor'),
        infinityToast: true,
      )).called(1);
    });
  });

  group('back online after an offline folder load:', () {
    // The harness shares one network mock across tests.
    setUp(() {
      clearInteractions(networkConnectionController);
      // Offline at the failure, so only internetRestored reloads unless a test says otherwise.
      when(networkConnectionController.isNetworkConnectionAvailable()).thenReturn(false);
    });

    testWidgets('reloads the folders once', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);
      expect(reload.count, 0);
      // The toast is mocked, so a real one stands in for the retry toast it shows.
      TMailToast.showToast('Retry toast', tester.element(find.byType(SizedBox).first));
      await tester.pumpAndSettle();
      expect(find.text('Retry toast'), findsOneWidget);

      online.add(null);
      await tester.pumpAndSettle();
      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 1);
      expect(mailboxController.currentMailboxState, State('server'));
      expect(find.text('Retry toast'), findsNothing);
    });

    testWidgets('reloads the folders once when the network came back before the failure was handled',
        (tester) async {
      // No internetRestored event: the network was back before the listener.
      _stubBackOnline();
      when(networkConnectionController.isNetworkConnectionAvailable()).thenReturn(true);
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      expect(reload.count, 1);
      expect(mailboxController.currentMailboxState, State('server'));
    });

    testWidgets('should not reload the folders while the network is still down', (tester) async {
      _stubBackOnline();
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      expect(reload.count, 0);
    });

    testWidgets('should not reload again while the first reload is still running', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload(answers: false);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      online.add(null);
      await tester.pump();
      online.add(null);
      await tester.pump();

      expect(reload.count, 1);
    });

    testWidgets('reloads the folders when back online after a manual retry failed offline', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      final failedRetry = Stream<Either<Failure, Success>>.value(
        Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
      );
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: failedRetry)),
          ));
      await launch(tester);

      mailboxController.retryActionOf(failedRetry)();
      await tester.pumpAndSettle();
      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 1);
      expect(mailboxController.currentMailboxState, State('server'));
    });

    testWidgets('should not reload again when back online while a manual retry is still running',
        (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload(answers: false);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      mailboxController.retryActionOf(reload.stream)();
      await tester.pump();
      online.add(null);
      await tester.pump();

      expect(reload.count, 1);
    });

    testWidgets('should not wait for the network when the failure is not a lost connection',
        (tester) async {
      _stubBackOnline();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const SocketError(), onRetry: _CountedReload().stream)),
          ));

      await launch(tester);

      verifyNever(networkConnectionController.internetRestored);
    });

    testWidgets('should not wait for the network when the failure cannot be retried', (tester) async {
      _stubBackOnline();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError())),
          ));

      await launch(tester);

      verifyNever(networkConnectionController.internetRestored);
    });

    testWidgets('should not reload the folders of an account no longer shown', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      final accountSource = ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId);
      when(getAllMailboxInteractor.execute(any, DelegationFixtures.aliceAccountId))
          .thenAnswer((_) => _cachedFoldersThen(
                Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
              ));
      // The folders of the newly shown account are still loading when the network is back.
      final pendingFolders = StreamController<Either<Failure, Success>>();
      addTearDown(pendingFolders.close);
      when(getAllMailboxInteractor.execute(any, DelegationFixtures.bobAccountId))
          .thenAnswer((_) => pendingFolders.stream);
      await launch(tester);

      accountSource.show(DelegationFixtures.bobAccountId);
      await tester.pump();
      online.add(null);
      await tester.pump();

      expect(reload.count, 0);
    });

    testWidgets('should not reload the folders once the session ended', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      final accountSource = ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      // Ending the session starts a new switch attempt and shows no account.
      accountSource.currentSwitchAttemptId++;
      accountSource.clear();
      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 0);
    });

    testWidgets('should not reload the folders once the server answered', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Right(GetAllMailboxSuccess(mailboxList: [_inbox], currentMailboxState: State('server'))),
          ));
      await mailboxController.refreshAllMailbox();
      await tester.pumpAndSettle();

      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 0);
    });

    testWidgets('should not reload the folders again after a retry from the toast succeeded',
        (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      mailboxController.retryActionOf(reload.stream)();
      await tester.pumpAndSettle();
      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 1);
    });

    testWidgets('should not reload the folders after the controller is closed', (tester) async {
      final online = _stubBackOnline();
      final reload = _CountedReload();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => _cachedFoldersThen(
            Left(GetAllMailboxFailure(const NoNetworkError(), onRetry: reload.stream)),
          ));
      await launch(tester);

      mailboxController.onClose();
      online.add(null);
      await tester.pumpAndSettle();

      expect(reload.count, 0);
    });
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
