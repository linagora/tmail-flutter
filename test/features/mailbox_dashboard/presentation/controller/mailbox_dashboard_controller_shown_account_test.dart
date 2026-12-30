import 'dart:async';
import 'package:contact/contact/model/autocomplete_capability.dart';
import 'package:flutter/services.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/ai_scribe/setup_ai_needs_action_setting_extension.dart';
import 'package:tmail_ui_user/main/utils/app_config.dart';
import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:http_parser/http_parser.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/read_actions.dart';
import 'package:model/email/mark_star_action.dart';
import 'package:email_recovery/email_recovery/email_recovery_action.dart';
import 'package:email_recovery/email_recovery/email_recovery_action_id.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_result.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/account_switch_view.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/account_switch_notifier.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/features/email/domain/model/mark_read_action.dart';
import 'package:tmail_ui_user/features/email/domain/model/move_action.dart';
import 'package:tmail_ui_user/features/email/domain/state/move_to_mailbox_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/restore_deleted_message_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/create_default_mailbox_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/get_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/refresh_changes_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/refresh_all_mailboxes_state.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_actions.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_download_attachment_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_preview_attachment_extension.dart';
import 'package:tmail_ui_user/features/thread/domain/state/move_multiple_email_to_mailbox_state.dart';
import 'package:tmail_ui_user/features/thread_detail/domain/model/email_in_thread_detail_info.dart';
import 'package:tmail_ui_user/features/thread/presentation/model/delete_action_type.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:contact/contact/model/capability_contact.dart';
import 'package:model/ai/ai_capabilities.dart';
import 'package:model/autocomplete/auto_complete_pattern.dart';
import 'package:tmail_ui_user/features/composer/domain/state/get_autocomplete_state.dart';
import 'package:tmail_ui_user/features/composer/domain/usecases/get_autocomplete_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_ai_needs_action_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/labels/handle_logic_label_extension.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/controller/web_socket_controller.dart';
import 'package:tmail_ui_user/features/identity_creator/domain/state/get_identity_cache_on_web_state.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/manage_account_arguments.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/features/destination_picker/presentation/model/destination_picker_arguments.dart';
import 'package:tmail_ui_user/features/email_recovery/presentation/model/email_recovery_arguments.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_create_new_rule_filter.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/premium_cta_context_extension.dart';
import 'package:tmail_ui_user/features/rules_filter_creator/presentation/model/rules_filter_creator_arguments.dart';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:fake_async/fake_async.dart';
import 'package:tmail_ui_user/features/email/domain/state/get_restored_deleted_message_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer, UncontrolledProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_load.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:labels/model/label.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:core/utils/platform_info.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/extensions/account_id_extensions.dart';
import 'package:rxdart/subjects.dart';
import 'package:tmail_ui_user/features/caching/utils/cache_utils.dart';
import 'package:tmail_ui_user/features/cleanup/domain/model/recent_search_cleanup_rule.dart';
import 'package:tmail_ui_user/features/cleanup/domain/usecases/cleanup_recent_search_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/cleanup_recent_search_extension.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/domain/model/open_edit_label_modal_params.dart';
import 'package:tmail_ui_user/features/labels/presentation/models/label_action_type.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/action/mailbox_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/handle_label_action_type_extension.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/mailbox_controller.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree_builder.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/utils/labels/label_method_action_define.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/datasource_impl/composer_session_cache_datasource_impl.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/repository/composer_cache_repository_impl.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/state/get_all_composer_cache_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/state/quick_search_email_state.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/domain/usecases/get_all_composer_cache_interactor.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/delegates/getx_account_switch_dashboard.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/extensions/handle_action_type_for_email_selection.dart';
import 'package:tmail_ui_user/main/exceptions/thrower/cache_exception_thrower.dart';
import 'package:tmail_ui_user/main/utils/ios_sharing_manager.dart';
import 'package:model/extensions/mailbox_extension.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/identities/bridge/account_identities_source.dart';
import 'package:tmail_ui_user/features/manage_account/domain/state/get_all_identities_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/search_more_email_interactor.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:universal_html/html.dart' as html;

import 'mailbox_dashboard_controller_test.mocks.dart';

import '../../../../fixtures/active_account_source_fixtures.dart';
import '../../../../fixtures/delegation_fixtures.dart';
import '../../../../fixtures/mailbox_fixtures.dart';
import '../../../../fixtures/route_arguments_recorder.dart';
import 'mailbox_dashboard_controller_test_harness.dart';
import '../../../../fixtures/account_identities_fixtures.dart';

void main() {
  setUpMailboxDashboardControllerTest();

  group('folders of the shown account:', () {
    void startMailboxController() => mailboxController = newMailboxController()..onInit();

    setUp(() {
      when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
      clearInteractions(getAllMailboxInteractor);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());
      Get.replace(mailboxDashboardController);
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = null;
    });

    test('loads the folders of my account once, when a new dashboard applies its session', () {
      final session = DelegationFixtures.session();
      mailboxDashboardController.sessionCurrent = session;
      final source = ActiveAccountSourceFixtures.putEmpty();
      startMailboxController();
      verifyNever(getAllMailboxInteractor.execute(any, any));

      source.applySession(session);

      verify(getAllMailboxInteractor.execute(session, DelegationFixtures.aliceAccountId)).called(1);
    });

    test('does not load the folders of a shown account before the dashboard has its session', () {
      mailboxDashboardController.sessionCurrent = null;
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);

      startMailboxController();

      verifyNever(getAllMailboxInteractor.execute(any, any));
    });

    test('loads the folders of the shown account at once when it starts after the session was applied', () {
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);

      startMailboxController();

      verify(getAllMailboxInteractor.execute(testSession, DelegationFixtures.bobAccountId)).called(1);
    });

    test('loads the folders of a newly shown account', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();

      source.show(DelegationFixtures.bobAccountId);

      verify(getAllMailboxInteractor.execute(testSession, DelegationFixtures.bobAccountId)).called(1);
    });

    test('does not reload the folders on a session re-read of the same account', () {
      mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      final source = ActiveAccountSourceFixtures.put(DelegationFixtures.session());
      startMailboxController();
      clearInteractions(getAllMailboxInteractor);

      source.applySession(DelegationFixtures.session(state: 'state-2'));

      verifyNever(getAllMailboxInteractor.execute(any, any));
    });

    test('the folder menu offers no filter while a delegated account is shown', () {
      ActiveAccountSourceFixtures.put(DelegationFixtures.session(), shownAccountId: DelegationFixtures.bobAccountId);

      expect(newMailboxController().canCreateFilter, isFalse);
    });

    test('the folder menu offers a filter while my own account is shown', () {
      ActiveAccountSourceFixtures.put(DelegationFixtures.session());

      expect(newMailboxController().canCreateFilter, isTrue);
    });

    test('the folder menu offers no deleted messages recovery while a delegated account is shown', () {
      ActiveAccountSourceFixtures.put(DelegationFixtures.session(), shownAccountId: DelegationFixtures.bobAccountId);

      expect(newMailboxController().canRecoverDeletedMessages, isFalse);
    });

    test('the folder menu offers deleted messages recovery while my own account is shown', () {
      ActiveAccountSourceFixtures.put(DelegationFixtures.session());

      expect(newMailboxController().canRecoverDeletedMessages, isTrue);
    });

    test('reports the folder load of the shown account with its switch attempt', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);

      startMailboxController();

      final (kind, load) = source.reportedLoads.single;
      expect(kind, ShownAccountLoadKind.folders);
      expect(load.attemptId, source.currentSwitchAttemptId);
    });

    test('loads the folders of the shown account again when a switch attempt asks for it', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      clearInteractions(getAllMailboxInteractor);

      source.requestReload();

      verify(getAllMailboxInteractor.execute(testSession, testAccountId)).called(1);
    });

    test('a closed MailboxController no longer reloads the folders when a switch attempt asks for it', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      mailboxController.onClose();
      clearInteractions(getAllMailboxInteractor);

      source.requestReload();

      verifyNever(getAllMailboxInteractor.execute(any, any));
    });

    test('the folders of an account shown before never reach the view once another one is shown', () async {
      final myFolders = StreamController<Either<Failure, Success>>();
      addTearDown(myFolders.close);
      when(getAllMailboxInteractor.execute(testSession, testAccountId)).thenAnswer((_) => myFolders.stream);
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();

      source.show(DelegationFixtures.bobAccountId);
      myFolders.add(Right(GetAllMailboxSuccess(mailboxList: [], currentMailboxState: State('alice-state'))));
      await pumpEventQueue();

      expect(mailboxController.currentMailboxState, isNull);
      expect(await source.reportedLoads.first.$2.result, isA<ShownAccountLoadDropped>());
    });

    for (final switched in [false, true]) {
      testWidgets('Retry on a failed folder load ${switched ? 'does nothing once another account is shown' : 'loads the folders again'}',
          (tester) async {
        // The mobile start reads its providers from the view.
        await pumpLocalizedApp(tester, container: ActiveAccountSourceFixtures.newContainer());
        // Never closed: a stream nobody listens to never completes its close.
        final retry = StreamController<Either<Failure, Success>>();
        when(getAllMailboxInteractor.execute(testSession, testAccountId)).thenAnswer((_) => Stream.value(
            Left(GetAllMailboxFailure(Exception(), onRetry: retry.stream))));
        final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
        clearInteractions(appToast);
        startMailboxController();
        await tester.pump();
        final retryAction = _retryActionOfToast(appToast);

        if (switched) source.show(DelegationFixtures.bobAccountId);
        retryAction();

        expect(retry.hasListener, !switched);
      });
    }

    test('a folder refresh of an account shown before never reaches the view once another one is shown', () async {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      final myFolders = StreamController<Either<Failure, Success>>();
      addTearDown(myFolders.close);
      when(getAllMailboxInteractor.execute(testSession, testAccountId)).thenAnswer((_) => myFolders.stream);
      await mailboxController.refreshAllMailbox();

      source.show(DelegationFixtures.bobAccountId);
      myFolders.add(Right(GetAllMailboxSuccess(mailboxList: [], currentMailboxState: State('alice-state'))));
      await pumpEventQueue();

      expect(mailboxController.currentMailboxState, isNull);
    });

    test('the folder changes of an account shown before never reach the view once another one is shown', () async {
      final myChanges = StreamController<Either<Failure, Success>>();
      when(refreshAllMailboxInteractor.execute(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((_) => myChanges.stream);
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      mailboxController.currentMailboxState = State('alice-state');
      mailboxDashboardController.dispatchMailboxUIAction(
          RefreshChangeMailboxAction(newState: State('alice-new-state')));
      await pumpEventQueue();

      source.show(DelegationFixtures.bobAccountId);
      myChanges.add(Right(RefreshChangesAllMailboxSuccess(
        mailboxList: [],
        currentMailboxState: State('alice-refreshed-state'),
      )));
      await myChanges.close();
      await pumpEventQueue();

      expect(mailboxController.currentMailboxState, isNull);
    });

    test('a folder change queued before another account is shown never runs once the folder state is cleared', () async {
      final myChanges = StreamController<Either<Failure, Success>>();
      when(refreshAllMailboxInteractor.execute(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((_) => myChanges.stream);
      clearInteractions(refreshAllMailboxInteractor);
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      final controller = newMailboxController()..onInit();
      mailboxController = controller;
      controller.currentMailboxState = State('alice-state');
      mailboxDashboardController.dispatchMailboxUIAction(
          RefreshChangeMailboxAction(newState: State('alice-new-state')));
      await pumpEventQueue();
      mailboxDashboardController.dispatchMailboxUIAction(
          RefreshChangeMailboxAction(newState: State('alice-newer-state')));
      await pumpEventQueue();

      source.show(DelegationFixtures.bobAccountId);
      myChanges.add(Right(RefreshChangesAllMailboxSuccess(
        mailboxList: [],
        currentMailboxState: State('alice-refreshed-state'),
      )));
      await myChanges.close();
      await pumpEventQueue();

      verify(refreshAllMailboxInteractor.execute(any, any, any, properties: anyNamed('properties'))).called(1);
      expect(controller.viewErrors, isEmpty);
      expect(controller.currentMailboxState, isNull);
    });

    for (final switched in [false, true]) {
      testWidgets('a failed folder changes refresh ${switched ? 'of an account shown before shows no error' : 'shows its error'}',
          (tester) async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        await pumpLocalizedApp(tester);
        final myChanges = StreamController<Either<Failure, Success>>();
        when(refreshAllMailboxInteractor.execute(any, any, any, properties: anyNamed('properties')))
            .thenAnswer((_) => myChanges.stream);
        final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
        startMailboxController();
        mailboxController.currentMailboxState = State('alice-state');
        mailboxDashboardController.dispatchMailboxUIAction(
            RefreshChangeMailboxAction(newState: State('alice-new-state')));
        await tester.pump();
        clearInteractions(appToast);

        if (switched) source.show(DelegationFixtures.bobAccountId);
        myChanges.addError(const ConnectionError());
        await myChanges.close();
        await tester.pump();

        if (switched) {
          verifyNever(appToast.showToastErrorMessage(any, any));
        } else {
          verify(appToast.showToastErrorMessage(any, any)).called(1);
        }
      });
    }

    test('the folders report the email list of the Inbox they open in the same attempt, before their own load ends',
        () async {
      final bobFolders = StreamController<Either<Failure, Success>>();
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => bobFolders.stream);
      final source = ActiveAccountSourceFixtures.putShowing(null);
      // A real tree and a real ThreadController, so the Inbox opens and its list loads as in the app.
      mailboxController = newMailboxController(mailboxTreeBuilder: TreeBuilder())..onInit();
      getEmailsInMailboxInteractor = MockGetEmailsInMailboxInteractor();
      Get.put<SearchEmailInteractor>(searchEmailInteractor);
      Get.put<SearchMoreEmailInteractor>(searchMoreEmailInteractor);
      threadController = Get.put(ThreadController(
        getEmailsInMailboxInteractor,
        refreshChangesEmailsInMailboxInteractor,
        loadMoreEmailsInMailboxInteractor,
        getEmailByIdInteractor,
        cleanAndGetEmailsInMailboxInteractor,
      ));
      addTearDown(() => Get.delete<ThreadController>(force: true));
      List<(ShownAccountLoadKind, int)>? reportedWhenFoldersEnded;

      source.show(DelegationFixtures.bobAccountId);
      final (_, folders) = source.reportedLoads.single;
      unawaited(folders.result.then((_) => reportedWhenFoldersEnded = [
            for (final (kind, load) in source.reportedLoads) (kind, load.attemptId),
          ]));
      bobFolders.add(Right(GetAllMailboxSuccess(
        mailboxList: [MailboxFixtures.inboxMailbox.toPresentationMailbox()],
        currentMailboxState: State('bob-state'),
      )));
      await bobFolders.close();
      await pumpEventQueue();

      expect(reportedWhenFoldersEnded, [
        (ShownAccountLoadKind.folders, folders.attemptId),
        (ShownAccountLoadKind.emailList, folders.attemptId),
      ]);
    });

    test('the folders of the account shown before are cleared once another one is shown', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      final aliceInbox = PresentationMailbox(MailboxId(Id('alice-inbox')));
      mailboxController.allMailboxes = [aliceInbox];
      mailboxController.currentMailboxState = State('alice-state');
      mailboxDashboardController.setMapMailboxById({aliceInbox.id: aliceInbox});

      source.show(DelegationFixtures.bobAccountId);

      expect(mailboxController.allMailboxes, isEmpty);
      expect(mailboxController.currentMailboxState, isNull);
      expect(mailboxDashboardController.mapMailboxById, isEmpty);
    });

    test('a reload of the account still shown keeps its folders on screen while they load', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      final aliceInbox = PresentationMailbox(MailboxId(Id('alice-inbox')));
      mailboxController.allMailboxes = [aliceInbox];

      source.requestReload();

      expect(mailboxController.allMailboxes, [aliceInbox]);
    });

    testWidgets('moving a folder opens the folder picker on the shown account, not on my own', (tester) async {
      mailboxDashboardController.accountId.value = testAccountId;
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      startMailboxController();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.destinationPicker);

      mailboxController.handleMailboxAction(
        recorder.context,
        MailboxActions.move,
        PresentationMailbox(MailboxId(Id('folder-1'))),
      );
      await tester.pumpAndSettle();

      expect((recorder.arguments as DestinationPickerArguments).accountId, DelegationFixtures.bobAccountId);
    });

    testWidgets('disallowing subaddressing changes the folder of the shown account, not of my own', (tester) async {
      clearInteractions(subaddressingInteractor);
      when(subaddressingInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      mailboxDashboardController.accountId.value = testAccountId;
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);
      startMailboxController();
      await pumpLocalizedApp(tester);

      mailboxController.handleMailboxAction(
        Get.context!,
        MailboxActions.disallowSubaddressing,
        PresentationMailbox(MailboxId(Id('folder-1'))),
      );

      verify(subaddressingInteractor.execute(any, DelegationFixtures.bobAccountId, any)).called(1);
    });

    testWidgets('copying the subaddress of a team folder copies the team address, not mine', (tester) async {
      final copied = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String?);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      startMailboxController();
      await pumpLocalizedApp(tester);

      mailboxController.handleMailboxAction(Get.context!, MailboxActions.copySubaddress, _putTeamProject(mailboxController));

      expect(copied, ['<team+Project@example.com>']);
    });

    testWidgets('allowing subaddressing on a team folder confirms with the team address, not mine', (tester) async {
      startMailboxController();
      await pumpLocalizedApp(tester);

      mailboxController.handleMailboxAction(Get.context!, MailboxActions.allowSubaddressing, _putTeamProject(mailboxController));
      await tester.pumpAndSettle();

      expect(find.textContaining('<team+Project@example.com>', findRichText: true), findsOneWidget);
    });

    group('default folders missing after the folders load:', () {
      setUp(() {
        clearInteractions(createDefaultMailboxInteractor);
        when(uuid.v1()).thenReturn('default-folder-id');
        // A real request ends with a state, so onDone does not see the folders load again.
        when(createDefaultMailboxInteractor.execute(any, any, any))
            .thenAnswer((_) => Stream.value(Left(CreateDefaultMailboxFailure(null))));
        mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      });

      Future<void> loadFoldersShowing(AccountId? shownAccountId) async {
        when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => Stream.value(Right(GetAllMailboxSuccess(
              mailboxList: [PresentationMailbox(MailboxId(Id('folder-1')), name: MailboxName('Folder'))],
              currentMailboxState: State('mailbox-state'),
            ))));
        ActiveAccountSourceFixtures.put(DelegationFixtures.session(), shownAccountId: shownAccountId);
        // A real tree, so the loaded folders go through the same path as in the app.
        mailboxController = newMailboxController(mailboxTreeBuilder: TreeBuilder())..onInit();
        mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
        await pumpEventQueue();
        expect(mailboxDashboardController.refreshingAllMailboxState.value, Right(RefreshAllMailboxSuccess()));
      }

      test('are created in my own account', () async {
        await loadFoldersShowing(null);

        verify(createDefaultMailboxInteractor.execute(any, DelegationFixtures.aliceAccountId, any)).called(1);
      });

      test('are not created in a delegated account', () async {
        await loadFoldersShowing(DelegationFixtures.bobAccountId);

        verifyNever(createDefaultMailboxInteractor.execute(any, any, any));
      });

      group('on iOS:', () {
        late MockIOSSharingManager iosSharingManager;

        setUp(() {
          debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          iosSharingManager = MockIOSSharingManager();
          when(iosSharingManager.isExistMailboxIdsBlockNotificationInKeyChain(any)).thenAnswer((_) async => true);
          Get.put<IOSSharingManager>(iosSharingManager);
          addTearDown(() => Get.delete<IOSSharingManager>());
        });

        test('the notification keychain gets the folders of my own account', () async {
          await loadFoldersShowing(null);

          verify(iosSharingManager.isExistMailboxIdsBlockNotificationInKeyChain(DelegationFixtures.aliceAccountId))
              .called(1);
        });

        test('the notification keychain never gets the folders of a delegated account', () async {
          await loadFoldersShowing(DelegationFixtures.bobAccountId);

          verifyZeroInteractions(iosSharingManager);
        });
      });
    });

    test('a closed MailboxController no longer loads the folders of a newly shown account', () {
      final source = ActiveAccountSourceFixtures.putShowing(testAccountId);
      startMailboxController();
      mailboxController.onClose();

      source.show(DelegationFixtures.bobAccountId);

      verifyNever(getAllMailboxInteractor.execute(any, DelegationFixtures.bobAccountId));
    });
  });

  group('session setup:', () {
    setUp(() {
      when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
      when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
      when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
    });

    test('a new dashboard shows my account of the session it sets up', () {
      ActiveAccountSourceFixtures.put(DelegationFixtures.session(username: 'someone@else.tld'));

      mailboxDashboardController.handleReloaded(DelegationFixtures.session());

      expect(mailboxDashboardController.activeAccountSource.activeAccount,
          ActiveAccount.personal(DelegationFixtures.session()));
    });

    test('a new dashboard starts without the account shown before', () {
      final source = ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );

      Get.put(mailboxDashboardController);

      expect(source.activeAccount, isNull);
    });

    testWidgets('a new dashboard started while its route builds does not modify a provider during the build',
        (tester) async {
      final container = ActiveAccountSourceFixtures.newContainer();
      ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
        container: container,
      );

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(builder: (_) {
            // GetPage runs its bindings while the route builds, and Get.put calls onInit at once.
            Get.put(mailboxDashboardController);
            return const SizedBox();
          }),
        ),
      ));

      expect(tester.takeException(), isNull);
    });

    test('a reader put by the bindings of a new dashboard never loads the account shown before', () {
      clearInteractions(getAllMailboxInteractor);
      when(getAllMailboxInteractor.execute(any, any)).thenAnswer((_) => const Stream.empty());
      // MailboxDashBoardBindings registers the dashboard, then MailboxController, whose field
      // initializer finds the dashboard and so runs its onInit first.
      Get.lazyPut(() => mailboxDashboardController);
      mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      final source = ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );

      mailboxController = Get.put(newMailboxController());
      addTearDown(() => Get.delete<MailboxController>(force: true));

      verifyNever(getAllMailboxInteractor.execute(any, any));

      source.applySession(DelegationFixtures.session());

      verify(getAllMailboxInteractor.execute(any, DelegationFixtures.aliceAccountId)).called(1);
      verifyNever(getAllMailboxInteractor.execute(any, DelegationFixtures.bobAccountId));
    });

    test('a reader loads the shown account only once the dashboard holds my account and own address', () {
      final source = ActiveAccountSourceFixtures.putEmpty();
      mailboxDashboardController.accountId.value = null;
      mailboxDashboardController.ownEmailAddress.value = '';
      final dashboardStateOnLoad = <(AccountId?, String)>[];
      addTearDown(source.watchShown((_) => dashboardStateOnLoad.add((
            mailboxDashboardController.accountId.value,
            mailboxDashboardController.ownEmailAddress.value,
          ))));

      mailboxDashboardController.handleReloaded(DelegationFixtures.session());

      expect(dashboardStateOnLoad, [(DelegationFixtures.aliceAccountId, DelegationFixtures.aliceAddress)]);
    });

    group('recent searches:', () {
      late _RecordingCleanupRecentSearchCacheInteractor cleanupInteractor;
      late ProviderContainer container;

      setUp(() {
        cleanupInteractor = _RecordingCleanupRecentSearchCacheInteractor();
        Get.put<CleanupRecentSearchCacheInteractor>(cleanupInteractor);
        addTearDown(() => Get.delete<CleanupRecentSearchCacheInteractor>());
        container = ActiveAccountSourceFixtures.newContainer();
        ActiveAccountSourceFixtures.put(DelegationFixtures.session(), container: container);
        Get.put(mailboxDashboardController);
      });

      List<AccountId> trimmedAccountIds() => cleanupInteractor.rules.map((rule) => rule.accountId).toList();

      test('a new dashboard trims the recent searches of my account once', () {
        mailboxDashboardController.handleReloaded(DelegationFixtures.session());

        expect(trimmedAccountIds(), [DelegationFixtures.aliceAccountId]);
      });

      test('a switch to a delegated account trims its recent searches once', () {
        mailboxDashboardController.handleReloaded(DelegationFixtures.session());
        cleanupInteractor.rules.clear();

        container.read(activeAccountProvider.notifier).select(DelegationFixtures.bobAccountId);

        expect(trimmedAccountIds(), [DelegationFixtures.bobAccountId]);
      });
    });

    test('ownerEmailAddress falls back to the identity-derived address when the session username is not an email', () {
      final usernameOnlySession = Session(
        {},
        {DelegationFixtures.aliceAccountId: Account(AccountName('alice'), true, false, {})},
        {},
        UserName('alice'),
        Uri.parse('http://domain.com/jmap'),
        Uri.parse('http://domain.com/download/{accountId}/{blobId}/?type={type}&name={name}'),
        Uri.parse('http://domain.com/upload/{accountId}'),
        Uri.parse('http://domain.com/eventSource?types={types}&closeAfter={closeafter}&ping={ping}'),
        State('state-1'),
      );
      ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId).show(
        DelegationFixtures.aliceAccountId,
        ActiveAccount.personal(usernameOnlySession),
      );
      mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
      mailboxDashboardController.ownEmailAddress.value = 'alice@domain.tld';

      expect(mailboxDashboardController.ownerEmailAddress, 'alice@domain.tld');
    });

    group('identities of a shown account that only has server defaults:', () {
      final serverDefault = Identity(
        id: IdentityId(Id('server-default')),
        email: DelegationFixtures.bobAddress,
        mayDelete: false,
      );

      setUp(putAccountIdentitiesSource);

      Future<void> loadOnlyServerDefaultOf(ActiveAccount shown) async {
        ActiveAccountSourceFixtures.putShowing(shown.accountId).show(shown.accountId, shown);
        mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
        when(getAllIdentitiesInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(Right(GetAllIdentitiesSuccess([serverDefault], null))));
        await Get.find<AccountIdentitiesSource>().refresh(DelegationFixtures.session(), shown.accountId).last;
        clearInteractions(getAllIdentitiesInteractor);
      }

      test('are kept for a delegated account', () async {
        await loadOnlyServerDefaultOf(
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );

        expect(mailboxDashboardController.listIdentities, [serverDefault]);
      });

      test('are not offered for my own account', () async {
        await loadOnlyServerDefaultOf(ActiveAccount.personal(DelegationFixtures.session()));

        expect(mailboxDashboardController.listIdentities, isEmpty);
      });

      test('are forgotten WHEN a new dashboard starts', () async {
        await loadOnlyServerDefaultOf(ActiveAccount.personal(DelegationFixtures.session()));

        Get.put(mailboxDashboardController);

        expect(Get.find<AccountIdentitiesSource>().cachedOf(DelegationFixtures.aliceAccountId), isNull,
            reason: 'the next signed-in account must not reuse them');
      });

      test('are not offered WHILE the identities of a newly shown account load', () async {
        final source = ActiveAccountSourceFixtures.putShowing(null);
        Get.put(mailboxDashboardController);
        mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
        mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
        final aliceIdentity = Identity(
          id: IdentityId(Id('alice-identity')),
          email: 'alice.alias@domain.tld',
          mayDelete: true,
        );
        when(getAllIdentitiesInteractor.execute(any, DelegationFixtures.aliceAccountId))
            .thenAnswer((_) => Stream.value(Right(GetAllIdentitiesSuccess([aliceIdentity], null))));
        final bobIdentities = StreamController<Either<Failure, Success>>();
        when(getAllIdentitiesInteractor.execute(any, DelegationFixtures.bobAccountId))
            .thenAnswer((_) => bobIdentities.stream);
        source.show(DelegationFixtures.aliceAccountId, ActiveAccount.personal(DelegationFixtures.session()));
        await pumpEventQueue();
        expect(mailboxDashboardController.listIdentities, [aliceIdentity]);

        source.show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
        await pumpEventQueue();

        verify(getAllIdentitiesInteractor.execute(any, DelegationFixtures.bobAccountId)).called(1);
        expect(mailboxDashboardController.listIdentities, isEmpty);

        bobIdentities.add(Right(GetAllIdentitiesSuccess([serverDefault], null)));
        await bobIdentities.close();
        await pumpEventQueue();

        expect(mailboxDashboardController.listIdentities, [serverDefault]);
      });

      testWidgets('are loaded again WHEN Settings closes, so a failed refresh there leaves no stale list', (tester) async {
        ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: DelegationFixtures.aliceAccountId,
        );
        mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
        mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
        when(getAllIdentitiesInteractor.execute(any, any))
            .thenAnswer((_) => Stream.value(Right(GetAllIdentitiesSuccess([serverDefault], null))));
        await tester.runAsync(() => Get.find<AccountIdentitiesSource>()
            .refresh(DelegationFixtures.session(), DelegationFixtures.aliceAccountId)
            .last);
        await RouteArgumentsRecorder.pump(tester, AppRoutes.settings);
        mailboxDashboardController.goToSettings();
        await tester.pumpAndSettle();
        clearInteractions(getAllIdentitiesInteractor);

        Get.back();
        await tester.pumpAndSettle();

        verify(getAllIdentitiesInteractor.execute(any, DelegationFixtures.aliceAccountId)).called(1);
      });
    });

    test('reads the label setting once when a session is applied', () {
      when(labelController.isLabelCapabilitySupported(any, any)).thenReturn(true);
      ActiveAccountSourceFixtures.putEmpty();
      Get.put(mailboxDashboardController);
      clearInteractions(labelController);

      mailboxDashboardController.handleReloaded(DelegationFixtures.session());

      verify(labelController.checkLabelSettingState(any, any)).called(1);
    });

    test('a switch to another account reloads the label setting once', () {
      when(labelController.isLabelCapabilitySupported(any, any)).thenReturn(true);
      Get.put(mailboxDashboardController);
      mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      final source = ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId);
      source.show(
        DelegationFixtures.bobAccountId,
        ActiveAccount.delegated(
          DelegationFixtures.session(),
          DelegationFixtures.bobAccountId,
        ),
      );
      clearInteractions(labelController);

      GetXAccountSwitchDashboard(mailboxDashboardController)
          .reloadLabelSettingForShownAccount();

      verify(labelController.checkLabelSettingState(
        DelegationFixtures.session(),
        DelegationFixtures.bobAccountId,
      )).called(1);
    });

    test(
      'a composer cache of an account shown before never reopens once another is shown',
      () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        StreamController<Either<Failure, Success>>? aliceCache;
        when(getAllComposerCacheInteractor.execute(any, any)).thenAnswer((_) {
          final pending = StreamController<Either<Failure, Success>>();
          addTearDown(pending.close);
          aliceCache ??= pending;
          return pending.stream;
        });
        when(mockTwakeAppManager.hasComposer).thenReturn(false);
        clearInteractions(composerManager);

        final source = ActiveAccountSourceFixtures.putShowing(null);
        Get.put(mailboxDashboardController);
        mailboxDashboardController.sessionCurrent = DelegationFixtures.session();

        source.show(
          DelegationFixtures.aliceAccountId,
          ActiveAccount.personal(DelegationFixtures.session()),
        );
        source.show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(
            DelegationFixtures.session(),
            DelegationFixtures.bobAccountId,
          ),
        );
        aliceCache!.add(Right(GetAllComposerCacheSuccess([
          ComposerCache(composerId: 'stale', composerIndex: 0),
        ])));
        await pumpEventQueue();

        verifyNever(composerManager.addListComposer(any));
      },
    );

    group('a composer cache of the switch target', () {
      late _GatedLoadSwitchView view;
      late Future<AccountSwitchResult> switching;
      late FakeActiveAccountSource source;

      setUp(() async {
        PlatformInfo.isTestingForWeb = true;
        when(getAllComposerCacheInteractor.execute(any, any)).thenAnswer(
          (_) => Stream.value(Right(GetAllComposerCacheSuccess([
            ComposerCache(composerId: 'kept', composerIndex: 0),
          ]))),
        );
        when(mockTwakeAppManager.hasComposer).thenReturn(false);
        source = ActiveAccountSourceFixtures.putShowing(DelegationFixtures.aliceAccountId);
        Get.put(mailboxDashboardController);
        mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
        clearInteractions(getAllComposerCacheInteractor);
        clearInteractions(composerManager);
        appProviderContainer.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());
        view = _GatedLoadSwitchView();
        switching = appProviderContainer
            .read(accountSwitchProvider.notifier)
            .switchTo(DelegationFixtures.bobAccountId, view);
        await pumpEventQueue();
        source.show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(DelegationFixtures.session(), DelegationFixtures.bobAccountId),
        );
      });

      tearDown(() {
        PlatformInfo.isTestingForWeb = false;
        appProviderContainer.read(accountSwitchProvider.notifier).endSession();
        appProviderContainer.invalidate(activeAccountProvider);
        appProviderContainer.invalidate(localSettingsProvider);
      });

      test('reopens only once the switch has ended, so its composers cannot make it fall back', () async {
        await pumpEventQueue();
        verifyNever(getAllComposerCacheInteractor.execute(any, any));

        view.load.complete();
        expect(await switching, isA<AccountSwitched>());
        await pumpEventQueue();

        verify(getAllComposerCacheInteractor.execute(
          DelegationFixtures.bobAccountId,
          DelegationFixtures.session().username,
        )).called(1);
        verify(composerManager.addListComposer(any)).called(1);
      });

      test('SHOULD NOT reopen WHEN the switch falls back to my account', () async {
        source.show(
          DelegationFixtures.aliceAccountId,
          ActiveAccount.personal(DelegationFixtures.session()),
        );
        view.load.completeError(StateError('folders failed'));
        expect(await switching, isA<AccountSwitchFailed>());
        await pumpEventQueue();

        verifyNever(getAllComposerCacheInteractor.execute(DelegationFixtures.bobAccountId, any));
        verify(getAllComposerCacheInteractor.execute(
          DelegationFixtures.aliceAccountId,
          DelegationFixtures.session().username,
        )).called(1);
      });
    });

    ({ComposerSessionCacheDatasourceImpl datasource, FakeActiveAccountSource source})
        useRealWebComposerCache() {
      PlatformInfo.isTestingForWeb = true;
      html.window.sessionStorage.clear();
      addTearDown(() {
        PlatformInfo.isTestingForWeb = false;
        html.window.sessionStorage.clear();
      });
      final datasource = ComposerSessionCacheDatasourceImpl(CacheExceptionThrower());
      when(getAllComposerCacheInteractor.execute(any, any)).thenAnswer(
        (inv) => GetAllComposerCacheInteractor(ComposerCacheRepositoryImpl(datasource))
            .execute(inv.positionalArguments[0], inv.positionalArguments[1]),
      );
      when(mockTwakeAppManager.hasComposer).thenReturn(false);
      clearInteractions(composerManager);
      final source = ActiveAccountSourceFixtures.putShowing(null);
      Get.put(mailboxDashboardController);
      mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      // The session owner stays Alice while Bob's mailbox is shown.
      mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
      return (datasource: datasource, source: source);
    }

    String composerCacheKey(AccountId accountId, String composerId) => TupleKey(
          EmailActionType.reopenComposerBrowser.name,
          accountId.asString,
          DelegationFixtures.session().username.value,
          composerId,
        ).toString();

    test(
      'a read while another account is shown misses the stored composer cache and keeps it',
      () async {
        final (:datasource, :source) = useRealWebComposerCache();
        const aliceComposerId = 'alice-composer';
        await datasource.saveComposerCache(
          DelegationFixtures.aliceAccountId,
          DelegationFixtures.session().username,
          ComposerCache(composerId: aliceComposerId, composerIndex: 0),
        );
        final aliceKey = composerCacheKey(DelegationFixtures.aliceAccountId, aliceComposerId);

        source.show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(
            DelegationFixtures.session(),
            DelegationFixtures.bobAccountId,
          ),
        );
        await pumpEventQueue();

        verifyNever(composerManager.addListComposer(any));
        expect(html.window.sessionStorage.containsKey(aliceKey), isTrue);
      },
    );

    test('the shown account reopens its own composer cache', () async {
      final (:datasource, :source) = useRealWebComposerCache();
      const bobComposerId = 'bob-composer';
      await datasource.saveComposerCache(
        DelegationFixtures.bobAccountId,
        DelegationFixtures.session().username,
        ComposerCache(composerId: bobComposerId, composerIndex: 0),
      );

      source.show(
        DelegationFixtures.bobAccountId,
        ActiveAccount.delegated(
          DelegationFixtures.session(),
          DelegationFixtures.bobAccountId,
        ),
      );
      await pumpEventQueue();

      final reopened = verify(composerManager.addListComposer(captureAny))
          .captured
          .single as List<ComposerArguments>;
      expect(reopened.map((arguments) => arguments.composerId), [bobComposerId]);
    });

    test('a reload on the same shown account restores its composer cache', () async {
      final (:datasource, :source) = useRealWebComposerCache();
      const aliceComposerId = 'alice-reload-composer';

      source.show(
        DelegationFixtures.aliceAccountId,
        ActiveAccount.personal(DelegationFixtures.session()),
      );
      await pumpEventQueue();

      await datasource.saveComposerCache(
        DelegationFixtures.aliceAccountId,
        DelegationFixtures.session().username,
        ComposerCache(composerId: aliceComposerId, composerIndex: 0),
      );
      clearInteractions(composerManager);

      mailboxDashboardController.handleReloaded(DelegationFixtures.session());
      await pumpEventQueue();

      final reopened = verify(composerManager.addListComposer(captureAny))
          .captured
          .single as List<ComposerArguments>;
      expect(reopened.map((arguments) => arguments.composerId), [aliceComposerId]);
    });

    test(
      'SHOULD NOT call getIdentityCacheOnWebInteractor '
      'WHEN composer cache lookup fails while a delegated account is shown',
      () async {
        final (:datasource, :source) = useRealWebComposerCache();
        when(getIdentityCacheOnWebInteractor.execute(any, any))
            .thenAnswer((_) => const Stream.empty());
        clearInteractions(getIdentityCacheOnWebInteractor);

        source.show(
          DelegationFixtures.bobAccountId,
          ActiveAccount.delegated(
            DelegationFixtures.session(),
            DelegationFixtures.bobAccountId,
          ),
        );
        await pumpEventQueue();
        clearInteractions(getIdentityCacheOnWebInteractor);

        mailboxDashboardController.handleFailureViewState(
          GetAllComposerCacheFailure(Exception('miss')),
        );
        await pumpEventQueue();

        verifyNever(getIdentityCacheOnWebInteractor.execute(any, any));
      },
    );

    test(
      'SHOULD call getIdentityCacheOnWebInteractor with Alice accountId '
      'WHEN composer cache lookup fails while my own account is shown',
      () async {
        final (:datasource, :source) = useRealWebComposerCache();
        when(getIdentityCacheOnWebInteractor.execute(any, any))
            .thenAnswer((_) => const Stream.empty());

        source.show(
          DelegationFixtures.aliceAccountId,
          ActiveAccount.personal(DelegationFixtures.session()),
        );
        await pumpEventQueue();
        clearInteractions(getIdentityCacheOnWebInteractor);

        mailboxDashboardController.handleFailureViewState(
          GetAllComposerCacheFailure(Exception('miss')),
        );
        await pumpEventQueue();

        verify(getIdentityCacheOnWebInteractor.execute(
          DelegationFixtures.aliceAccountId,
          DelegationFixtures.session().username,
        )).called(1);
      },
    );
  });

  group('Settings entries:', () {
    final settingsEntries = <(String, void Function())>[
      ('Manage account', () => mailboxDashboardController.goToSettings()),
      ('the vacation banner link', () => mailboxDashboardController.goToVacationSetting()),
      (
        'the identity restore after a web reload',
        () => mailboxDashboardController.handleSuccessViewState(GetIdentityCacheOnWebSuccess(null)),
      ),
    ];

    setUp(() => mailboxDashboardController.sessionCurrent = DelegationFixtures.session());

    for (final (entry, open) in settingsEntries) {
      testWidgets('$entry does not open Settings while a delegated account is shown', (tester) async {
        ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: DelegationFixtures.bobAccountId,
        );
        final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.settings);

        open();
        await tester.pumpAndSettle();

        expect(recorder.arguments, isNull);
        expect(Get.currentRoute, isNot(AppRoutes.settings));
      });

      testWidgets('$entry opens Settings on my own session while my own account is shown', (tester) async {
        ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: DelegationFixtures.aliceAccountId,
        );
        final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.settings);

        open();
        await tester.pumpAndSettle();

        expect((recorder.arguments as ManageAccountArguments).session, DelegationFixtures.session());
      });
    }
  });

  group('actions on my own account:', () {
    final alice = DelegationFixtures.aliceAccountId;

    setUp(() {
      mailboxDashboardController.sessionCurrent = DelegationFixtures.session();
      mailboxDashboardController.accountId.value = alice;
    });

    void showDelegated() => ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: DelegationFixtures.bobAccountId,
        );

    void showMine() => ActiveAccountSourceFixtures.putForThisTest(
          DelegationFixtures.session(),
          shownAccountId: alice,
        );

    testWidgets('recover deleted messages does not open while a delegated account is shown', (tester) async {
      showDelegated();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.emailRecovery);

      mailboxDashboardController.gotoEmailRecovery();
      await tester.pumpAndSettle();

      expect(recorder.arguments, isNull);
      expect(Get.currentRoute, isNot(AppRoutes.emailRecovery));
    });

    testWidgets('recover deleted messages opens on my own account while my own account is shown', (tester) async {
      showMine();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.emailRecovery);

      mailboxDashboardController.gotoEmailRecovery();
      await tester.pumpAndSettle();

      expect((recorder.arguments as EmailRecoveryArguments).accountId, alice);
    });

    testWidgets('create a rule does not open while a delegated account is shown', (tester) async {
      showDelegated();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);

      unawaited(mailboxDashboardController.openCreateEmailRuleView());
      await tester.pumpAndSettle();

      expect(recorder.arguments, isNull);
      expect(Get.currentRoute, isNot(AppRoutes.rulesFilterCreator));
    });

    testWidgets('create a rule opens on my own account while my own account is shown', (tester) async {
      showMine();
      final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.rulesFilterCreator);

      unawaited(mailboxDashboardController.openCreateEmailRuleView());
      await tester.pumpAndSettle();

      expect((recorder.arguments as RulesFilterCreatorArguments).accountId, alice);
    });

    test('premium is not offered while a delegated account is shown', () {
      showDelegated();

      expect(mailboxDashboardController.currentPremiumCtaContext, isNull);
    });

    test('premium is offered on my own account while my own account is shown', () {
      showMine();

      expect(mailboxDashboardController.currentPremiumCtaContext?.accountId, alice);
    });
  });

  group('restored messages polling:', () {
    setUp(() {
      mailboxDashboardController.sessionCurrent = testSession;
      clearInteractions(getRestoredDeletedMessageInteractor);
      when(getRestoredDeletedMessageInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
    });

    test('stops once a logout cleared the shown account', () {
      ActiveAccountSourceFixtures.putShowing(null);

      mailboxDashboardController.handleSuccessViewState(RestoreDeletedMessageSuccess(
          EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))), testAccountId));

      verifyNever(getRestoredDeletedMessageInteractor.execute(any, any, any));
    });

    test('polls the account the restore started on, even once another account is shown', () {
      ActiveAccountSourceFixtures.putShowing(DelegationFixtures.carolAccountId);

      mailboxDashboardController.handleSuccessViewState(RestoreDeletedMessageSuccess(
          EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))),
          DelegationFixtures.bobAccountId));

      verify(getRestoredDeletedMessageInteractor.execute(any, DelegationFixtures.bobAccountId, any))
          .called(1);
    });

    for (final (shownAccountId, refreshes) in [
      (DelegationFixtures.bobAccountId, true),
      (DelegationFixtures.carolAccountId, false),
    ]) {
      test('a restore polled on bob ${refreshes ? 'refreshes' : 'does not refresh'} the restored messages '
          'folder while ${shownAccountId.id.value} is shown', () {
        ActiveAccountSourceFixtures.putShowing(shownAccountId);
        mailboxDashboardController.selectedMailbox.value =
            PresentationMailbox(MailboxId(Id('restored')), role: PresentationMailbox.roleRecovered);
        mailboxDashboardController.emailUIAction.value = null;

        mailboxDashboardController.handleSuccessViewState(GetRestoredDeletedMessageInProgress(
          EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))),
          DelegationFixtures.bobAccountId,
        ));

        expect(mailboxDashboardController.emailUIAction.value, refreshes ? isA<RefreshChangeEmailAction>() : isNull);
      });
    }

    for (final (shownAccountId, offersOpen) in [
      (DelegationFixtures.bobAccountId, true),
      (DelegationFixtures.carolAccountId, false),
    ]) {
      testWidgets('a restore finished on bob ${offersOpen ? 'offers' : 'offers no'} button to open its folder '
          'while ${shownAccountId.id.value} is shown', (tester) async {
        await pumpLocalizedApp(tester);
        clearInteractions(appToast);
        ActiveAccountSourceFixtures.putShowing(shownAccountId);

        mailboxDashboardController.handleSuccessViewState(GetRestoredDeletedMessageCompleted(
          EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))),
          DelegationFixtures.bobAccountId,
          recoveredMailbox: Mailbox(id: MailboxId(Id('bob-restored'))),
        ));

        if (offersOpen) {
          verify(_showToastWithAction(appToast)).called(1);
          verifyNever(appToast.showToastSuccessMessage(any, any));
        } else {
          verifyNever(_showToastWithAction(appToast));
          verify(appToast.showToastSuccessMessage(any, any)).called(1);
        }
      });
    }

    for (final switched in [false, true]) {
      testWidgets('Open on a restore finished on bob ${switched ? 'does nothing once carol is shown' : 'opens its folder'}',
          (tester) async {
        await pumpLocalizedApp(tester);
        clearInteractions(appToast);
        final source = ActiveAccountSourceFixtures.putShowing(DelegationFixtures.bobAccountId);
        mailboxDashboardController.mailboxUIAction.value = null;
        mailboxDashboardController.handleSuccessViewState(GetRestoredDeletedMessageCompleted(
          EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))),
          DelegationFixtures.bobAccountId,
          recoveredMailbox: Mailbox(id: MailboxId(Id('bob-restored'))),
        ));
        final open = verify(appToast.showToastMessage(
          any,
          any,
          actionName: anyNamed('actionName'),
          onActionClick: captureAnyNamed('onActionClick'),
          actionIcon: anyNamed('actionIcon'),
          leadingSVGIcon: anyNamed('leadingSVGIcon'),
          leadingSVGIconColor: anyNamed('leadingSVGIconColor'),
          backgroundColor: anyNamed('backgroundColor'),
          textColor: anyNamed('textColor'),
        )).captured.single as Function;

        if (switched) source.show(DelegationFixtures.carolAccountId);
        open();

        final action = mailboxDashboardController.mailboxUIAction.value;
        if (switched) {
          expect(action, isNull);
        } else {
          expect((action as OpenMailboxAction).presentationMailbox.id, MailboxId(Id('bob-restored')));
        }
      });
    }

    test('keeps polling the account the restore started on while it is in progress', () {
      ActiveAccountSourceFixtures.putShowing(DelegationFixtures.carolAccountId);
      final recoveryAction = EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1')));

      fakeAsync((async) {
        mailboxDashboardController.handleSuccessViewState(
            GetRestoredDeletedMessageInProgress(recoveryAction, DelegationFixtures.bobAccountId));
        async.elapse(const Duration(seconds: 2));
      });

      verify(getRestoredDeletedMessageInteractor.execute(any, DelegationFixtures.bobAccountId, any))
          .called(1);
    });
  });

  group('empty spam folder:', () {
    setUp(() {
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = testAccountId;
      clearInteractions(emptySpamFolderInteractor);
      clearInteractions(clearMailboxInteractor);
    });

    test('never falls back to my own account once a logout cleared the shown account', () {
      ActiveAccountSourceFixtures.putShowing(null);

      mailboxDashboardController.emptySpamFolderAction(spamFolderId: MailboxId(Id('spam')), totalEmails: 2);

      verifyNever(emptySpamFolderInteractor.execute(any, any, any, any, any));
      verifyNever(clearMailboxInteractor.execute(any, any, any, any));
    });
  });

  group('readers of the shown account:', () {
    final bob = DelegationFixtures.bobAccountId;
    final destinationId = MailboxId(Id('destination'));
    final email = PresentationEmail(
      id: EmailId(Id('email-1')),
      mailboxIds: {testMailboxId: true},
      mailboxContain: PresentationMailbox(testMailboxId),
    );

    void stubInteractorsWithEmptyStreams() {
      when(deleteEmailPermanentlyInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(deleteMultipleEmailsPermanentlyInteractor.execute(any, any, any, any))
          .thenAnswer((_) => const Stream.empty());
      when(markAsEmailReadInteractor.execute(any, any, any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(markAsStarEmailInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(markAsMultipleEmailReadInteractor.execute(any, any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(markAsStarMultipleEmailInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(markAsMailboxReadInteractor.execute(any, any, any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(moveToMailboxInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(moveMultipleEmailToMailboxInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(unsubscribeEmailInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(restoreDeletedMessageInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(getRestoredDeletedMessageInteractor.execute(any, any, any)).thenAnswer((_) => const Stream.empty());
      when(emptySpamFolderInteractor.execute(any, any, any, any, any)).thenAnswer((_) => const Stream.empty());
      when(clearMailboxInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
    }

    setUp(() {
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = testAccountId;
      mailboxDashboardController.selectedMailbox.value = PresentationMailbox(
        testMailboxId,
        unreadEmails: UnreadEmails(UnsignedInt(3)),
      );
      mailboxDashboardController.setMapDefaultMailboxIdByRole({
        PresentationMailbox.roleSpam: MailboxId(Id('spam')),
        PresentationMailbox.roleInbox: MailboxId(Id('inbox')),
        PresentationMailbox.roleArchive: MailboxId(Id('archive')),
        PresentationMailbox.roleTrash: MailboxId(Id('trash')),
      });
      mailboxDashboardController.mapMailboxById = {
        testMailboxId: PresentationMailbox(testMailboxId),
      };
      ActiveAccountSourceFixtures.putShowing(bob);
      clearInteractions(appToast);
      for (final interactor in [
        deleteEmailPermanentlyInteractor,
        deleteMultipleEmailsPermanentlyInteractor,
        markAsEmailReadInteractor,
        markAsStarEmailInteractor,
        markAsMultipleEmailReadInteractor,
        markAsStarMultipleEmailInteractor,
        markAsMailboxReadInteractor,
        moveToMailboxInteractor,
        moveMultipleEmailToMailboxInteractor,
        unsubscribeEmailInteractor,
        restoreDeletedMessageInteractor,
        getRestoredDeletedMessageInteractor,
        emptySpamFolderInteractor,
        clearMailboxInteractor,
        spamReportController,
        downloadAttachmentForWebInteractor,
        parseEmailByBlobIdInteractor,
      ]) {
        clearInteractions(interactor);
      }
      when(spamReportController.enableSpamReport).thenReturn(true);
      when(downloadController.uuid).thenReturn(uuid);
      when(uuid.v4()).thenReturn('task-1');
      when(downloadController.dynamicUrlInterceptors).thenReturn(dynamicUrlInterceptors);
      when(downloadController.downloadAttachmentForWebInteractor).thenReturn(downloadAttachmentForWebInteractor);
      when(downloadController.parseEmailByBlobIdInteractor).thenReturn(parseEmailByBlobIdInteractor);
      when(downloadAttachmentForWebInteractor.execute(
        any,
        any,
        any,
        any,
        onReceiveController: anyNamed('onReceiveController'),
        cancelToken: anyNamed('cancelToken'),
        previewerSupported: anyNamed('previewerSupported'),
        sourceView: anyNamed('sourceView'),
      )).thenAnswer((_) => const Stream.empty());
      when(parseEmailByBlobIdInteractor.execute(any, any, any, any)).thenAnswer((_) => const Stream.empty());
      stubInteractorsWithEmptyStreams();
    });

    /// Runs [act] in a localized app, then taps the undo action of the move toast it shows.
    Future<void> undoMove(WidgetTester tester, Success moveSuccess) async {
      await pumpLocalizedApp(tester);
      mailboxDashboardController.handleSuccessViewState(moveSuccess);
      final undo = verify(appToast.showToastMessage(
        any,
        any,
        actionName: anyNamed('actionName'),
        onActionClick: captureAnyNamed('onActionClick'),
        actionIcon: anyNamed('actionIcon'),
        leadingSVGIcon: anyNamed('leadingSVGIcon'),
        leadingSVGIconColor: anyNamed('leadingSVGIconColor'),
        backgroundColor: anyNamed('backgroundColor'),
        textColor: anyNamed('textColor'),
      )).captured.single as Function;
      undo();
    }

    void expectDownloadInShownAccount() => verify(downloadAttachmentForWebInteractor.execute(
          any,
          any,
          bob,
          any,
          onReceiveController: anyNamed('onReceiveController'),
          cancelToken: anyNamed('cancelToken'),
          previewerSupported: anyNamed('previewerSupported'),
          sourceView: anyNamed('sourceView'),
        )).called(1);

    test('archiveMessage skips team mailbox mail', () {
      mailboxDashboardController.mapMailboxById = {
        testMailboxId: PresentationMailbox(
          testMailboxId,
          parentId: MailboxId(Id('team-root')),
          namespace: Namespace('TeamMailbox[bob-guests@example.com]'),
        ),
      };

      mailboxDashboardController.archiveMessage(email);

      verifyNever(moveToMailboxInteractor.execute(any, any, any, any));
    });

    final interactorReaders = <({
      String name,
      Future<void> Function(WidgetTester tester) act,
      void Function() expectShownAccount,
    })>[
      (
        name: 'deleteEmailPermanently',
        act: (_) async => mailboxDashboardController.deleteEmailPermanently(email),
        expectShownAccount: () => verify(deleteEmailPermanentlyInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'markAsEmailRead',
        act: (_) async => mailboxDashboardController.markAsEmailRead(
            email.id!, ReadActions.markAsRead, MarkReadAction.tap, testMailboxId),
        expectShownAccount: () =>
            verify(markAsEmailReadInteractor.execute(any, bob, any, any, any, any)).called(1),
      ),
      (
        name: 'markAsStarEmail',
        act: (_) async => mailboxDashboardController.markAsStarEmail(email, MarkStarAction.markStar),
        expectShownAccount: () => verify(markAsStarEmailInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'markAsReadSelectedMultipleEmail',
        act: (_) async =>
            mailboxDashboardController.markAsReadSelectedMultipleEmail([email], ReadActions.markAsRead),
        expectShownAccount: () =>
            verify(markAsMultipleEmailReadInteractor.execute(any, bob, any, any, any)).called(1),
      ),
      (
        name: 'markAsStarSelectedMultipleEmail',
        act: (_) async =>
            mailboxDashboardController.markAsStarSelectedMultipleEmail([email], MarkStarAction.markStar),
        expectShownAccount: () => verify(markAsStarMultipleEmailInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'dragging emails to the favorite folder',
        act: (_) async => mailboxDashboardController.dragSelectedMultipleEmailToMailboxAction(
            [email], PresentationMailbox(destinationId, role: PresentationMailbox.roleFavorite)),
        expectShownAccount: () => verify(markAsStarMultipleEmailInteractor.execute(any, bob, any, any)).called(1),
      ),
      for (final role in [PresentationMailbox.roleTrash, PresentationMailbox.roleSpam, null])
        (
          name: 'dragging an email to the ${role?.value ?? 'other'} folder',
          act: (_) async => mailboxDashboardController.dragSelectedMultipleEmailToMailboxAction(
              [email], PresentationMailbox(destinationId, role: role)),
          expectShownAccount: () => verify(moveToMailboxInteractor.execute(any, bob, any, any)).called(1),
        ),
      (
        name: 'archiveMessage moves personal mail once',
        act: (_) async => mailboxDashboardController.archiveMessage(email),
        expectShownAccount: () => verify(moveToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'undoing the move of an email',
        act: (tester) => undoMove(
          tester,
          MoveToMailboxSuccess(
            email.id!,
            testMailboxId,
            destinationId,
            MoveAction.moving,
            EmailActionType.moveToMailbox,
            originalMailboxIdsWithEmailIds: {testMailboxId: [email.id!]},
            emailIdsWithReadStatus: {email.id!: false},
          ),
        ),
        expectShownAccount: () => verify(moveToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'undoing the move of selected emails',
        act: (tester) => undoMove(
          tester,
          MoveMultipleEmailToMailboxAllSuccess(
            [email.id!],
            destinationId,
            MoveAction.moving,
            EmailActionType.moveToMailbox,
            originalMailboxIdsWithEmailIds: {testMailboxId: [email.id!]},
            emailIdsWithReadStatus: {email.id!: false},
          ),
        ),
        expectShownAccount: () =>
            verify(moveMultipleEmailToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'unSpamSelectedMultipleEmail',
        act: (_) async => mailboxDashboardController.unSpamSelectedMultipleEmail([email]),
        expectShownAccount: () =>
            verify(moveMultipleEmailToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'moveMultipleEmailInThreadDetail',
        act: (_) async => mailboxDashboardController.moveMultipleEmailInThreadDetail(
          [
            EmailInThreadDetailInfo(
              emailId: email.id!,
              keywords: null,
              mailboxIds: {testMailboxId: true},
              isValidToDisplay: true,
            ),
          ],
          destinationMailboxId: destinationId,
          emailActionType: EmailActionType.moveToMailbox,
        ),
        expectShownAccount: () =>
            verify(moveMultipleEmailToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'deleting the selected emails permanently',
        act: (tester) async {
          await pumpLocalizedApp(tester);
          mailboxDashboardController.deleteSelectionEmailsPermanently(
            Get.context!,
            DeleteActionType.multiple,
            listEmails: [email],
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(AppLocalizations.of(Get.context!).delete).last);
          await tester.pumpAndSettle();
        },
        expectShownAccount: () =>
            verify(deleteMultipleEmailsPermanentlyInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'markAsReadMailboxAction',
        act: (tester) async {
          await pumpLocalizedApp(tester);
          mailboxDashboardController.markAsReadMailboxAction(Get.context!);
        },
        expectShownAccount: () =>
            verify(markAsMailboxReadInteractor.execute(any, bob, any, any, any, any)).called(1),
      ),
      (
        name: 'moving emails to the trash from a virtual folder',
        act: (_) async {
          mailboxDashboardController.selectedMailbox.value =
              PresentationMailbox(destinationId, role: PresentationMailbox.roleFavorite);
          mailboxDashboardController.moveEmailsToFolder([email], EmailActionType.moveToTrash);
        },
        expectShownAccount: () =>
            verify(moveMultipleEmailToMailboxInteractor.execute(any, bob, any, any)).called(1),
      ),
      (
        name: 'downloadMessageAsEML',
        act: (_) async => mailboxDashboardController.downloadMessageAsEML(
            presentationEmail: PresentationEmail(id: email.id, blobId: Id('blob-1'))),
        expectShownAccount: expectDownloadInShownAccount,
      ),
      (
        name: 'downloadAttachment',
        act: (_) async {
          PlatformInfo.isTestingForWeb = true;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          mailboxDashboardController.downloadAttachment(attachment: Attachment(blobId: Id('blob-1')));
        },
        expectShownAccount: expectDownloadInShownAccount,
      ),
      (
        name: 'previewAttachment of an EML file',
        act: (tester) async {
          final recorder = await RouteArgumentsRecorder.pump(tester, AppRoutes.emailEMLPreviewer);
          mailboxDashboardController.previewAttachment(
            context: recorder.context,
            attachment: Attachment(blobId: Id('blob-1'), type: MediaType('message', 'rfc822')),
            onPreviewOrDownloadAction: (_, __) {},
          );
          // The loading dialog it opens stays for a least loading time and waits for the parse
          // result, which never comes here.
          await tester.pump(SmartDialog.config.loading.leastLoadingTime);
          unawaited(SmartDialog.dismiss());
          await tester.pump(const Duration(seconds: 1));
        },
        expectShownAccount: () => verify(parseEmailByBlobIdInteractor.execute(bob, any, any, any)).called(1),
      ),
      (
        name: 'refreshSpamReportBanner',
        act: (_) async => mailboxDashboardController.refreshSpamReportBanner(),
        expectShownAccount: () => verify(spamReportController.getSpamMailboxCached(bob, any)).called(1),
      ),
      (
        name: 'unsubscribeMail',
        act: (_) async => mailboxDashboardController.unsubscribeMail(email.id!),
        expectShownAccount: () => verify(unsubscribeEmailInteractor.execute(any, bob, any)).called(1),
      ),
      (
        name: 'emptySpamFolderAction without Mailbox/clear',
        act: (_) async => mailboxDashboardController.emptySpamFolderAction(totalEmails: 2),
        expectShownAccount: () =>
            verify(emptySpamFolderInteractor.execute(any, bob, MailboxId(Id('spam')), 2, any)).called(1),
      ),
      (
        name: 'emptySpamFolderAction with Mailbox/clear in the shown account only',
        act: (_) async {
          mailboxDashboardController.sessionCurrent = Session(
            {},
            {
              testAccountId: Account(AccountName('me'), true, false, {}),
              bob: Account(AccountName('bob'), false, false, {
                CapabilityIdentifier.jmapMailboxClear: DefaultCapability(<String, dynamic>{}),
              }),
            },
            {},
            UserName('data'),
            google,
            google,
            google,
            google,
            State('1'),
          );
          mailboxDashboardController.emptySpamFolderAction();
        },
        expectShownAccount: () => verify(clearMailboxInteractor.execute(
              any,
              bob,
              MailboxId(Id('spam')),
              PresentationMailbox.roleSpam,
            )).called(1),
      ),
      (
        name: 'handleRestoreEmailAction',
        act: (_) async => mailboxDashboardController.handleRestoreEmailAction(EmailRecoveryAction()),
        expectShownAccount: () => verify(restoreDeletedMessageInteractor.execute(any, bob, any)).called(1),
      ),
      (
        name: 'polling the restored messages',
        act: (_) async => mailboxDashboardController.handleSuccessViewState(RestoreDeletedMessageSuccess(
            EmailRecoveryAction(id: EmailRecoveryActionId(Id('recovery-1'))), bob)),
        expectShownAccount: () => verify(getRestoredDeletedMessageInteractor.execute(any, bob, any)).called(1),
      ),
    ];

    for (final reader in interactorReaders) {
      testWidgets('${reader.name} acts on the shown account, not on my own', (tester) async {
        await reader.act(tester);

        reader.expectShownAccount();
      });
    }

    final pickerReaders = <({String name, String route, Future<void> Function() open, AccountId? Function(Object?) accountIdOf})>[
      (
        name: 'moveEmailsToMailbox',
        route: AppRoutes.destinationPicker,
        open: () => mailboxDashboardController.moveEmailsToMailbox([email]),
        accountIdOf: (arguments) => (arguments as DestinationPickerArguments).accountId,
      ),
      (
        name: 'selectFolderSearchFilter',
        route: AppRoutes.destinationPicker,
        open: () => mailboxDashboardController.selectFolderSearchFilter(),
        accountIdOf: (arguments) => (arguments as DestinationPickerArguments).accountId,
      ),
    ];

    for (final reader in pickerReaders) {
      testWidgets('${reader.name} opens its page on the shown account, not on my own', (tester) async {
        final recorder = await RouteArgumentsRecorder.pump(tester, reader.route);

        unawaited(reader.open());
        await tester.pumpAndSettle();

        expect(reader.accountIdOf(recorder.arguments), bob);
      });
    }

    testWidgets('moveEmailsToMailbox moves the emails in the shown account once a folder is picked', (tester) async {
      await RouteArgumentsRecorder.pump(tester, AppRoutes.destinationPicker);

      unawaited(mailboxDashboardController.moveEmailsToMailbox([email]));
      await tester.pumpAndSettle();
      Get.back(result: PresentationMailbox(destinationId));
      await tester.pumpAndSettle();

      verify(moveMultipleEmailToMailboxInteractor.execute(any, bob, any, any)).called(1);
    });

    test('currentAccountId of the label mixins is the shown account', () {
      expect(mailboxDashboardController.currentAccountId, bob);
    });
  });

  group('capabilities of the shown account:', () {
    final alice = DelegationFixtures.aliceAccountId;
    final bob = DelegationFixtures.bobAccountId;
    late MockGetAutoCompleteInteractor getAutoCompleteInteractor;

    Session sessionWithBob(Set<CapabilityIdentifier> bobCapabilities) =>
        DelegationFixtures.sessionWithBobCapabilities(
          {CapabilityIdentifier.jmapMail, ...bobCapabilities},
          myExtraCapabilities: {AiCapabilities.aiCapability, tmailContactCapabilityIdentifier},
        );

    void showBobIn(Session session) {
      mailboxDashboardController.sessionCurrent = session;
      mailboxDashboardController.accountId.value = alice;
      ActiveAccountSourceFixtures.putForThisTest(session, shownAccountId: bob);
    }

    void showBobWith(Set<CapabilityIdentifier> bobCapabilities) => showBobIn(sessionWithBob(bobCapabilities));

    Session sessionWithBobAutocompleteMinLength(UnsignedInt? minInputLength) {
      final base = sessionWithBob({});
      final bobAccount = base.accounts[bob]!;
      return Session(
        base.capabilities,
        {
          ...base.accounts,
          bob: Account(bobAccount.name, false, false, {
            ...bobAccount.accountCapabilities,
            tmailContactCapabilityIdentifier: AutocompleteCapability(minInputLength: minInputLength),
          }),
        },
        base.primaryAccounts,
        base.username,
        base.apiUrl,
        base.downloadUrl,
        base.uploadUrl,
        base.eventSourceUrl,
        base.state,
      );
    }

    setUp(() {
      getAutoCompleteInteractor = MockGetAutoCompleteInteractor();
      Get.put<GetAutoCompleteInteractor>(getAutoCompleteInteractor);
      when(getAutoCompleteInteractor.execute(any)).thenAnswer((_) async => Right(GetAutoCompleteSuccess([])));
    });

    tearDown(() => Get.delete<GetAutoCompleteInteractor>());

    test('SHOULD NOT offer AI Needs Action while the shown delegated account has no AI, even though mine has', () {
      showBobWith({});

      expect(mailboxDashboardController.isAiCapabilitySupported, isFalse);
    });

    test('offers AI Needs Action while the shown delegated account has AI', () {
      showBobWith({AiCapabilities.aiCapability});

      expect(mailboxDashboardController.isAiCapabilitySupported, isTrue);
    });

    test('SHOULD NOT suggest contacts while the shown delegated account has no contact autocomplete, even though mine has', () async {
      showBobWith({});

      final suggestions = await mailboxDashboardController.getContactSuggestion('carol');

      expect(suggestions, isEmpty);
      verifyNever(getAutoCompleteInteractor.execute(any));
    });

    test('suggests the contacts of the shown delegated account, not of my own', () async {
      showBobWith({tmailContactCapabilityIdentifier});

      await mailboxDashboardController.getContactSuggestion('carol');

      final pattern = verify(getAutoCompleteInteractor.execute(captureAny)).captured.single as AutoCompletePattern;
      expect(pattern.accountId, bob);
    });

    test('a switch takes the autocomplete length of the shown delegated account', () {
      showBobIn(sessionWithBobAutocompleteMinLength(UnsignedInt(5)));

      GetXAccountSwitchDashboard(mailboxDashboardController).setUpAutocompleteForShownAccount();

      expect(mailboxDashboardController.minInputLengthAutocomplete, 5);
    });

    test('SHOULD NOT keep my own autocomplete length after a switch to a delegated account that sets none', () {
      mailboxDashboardController.minInputLengthAutocomplete = 7;
      showBobIn(sessionWithBobAutocompleteMinLength(null));

      GetXAccountSwitchDashboard(mailboxDashboardController).setUpAutocompleteForShownAccount();

      expect(mailboxDashboardController.minInputLengthAutocomplete, AppConfig.defaultMinInputLengthAutocomplete);
    });

    for (final bobHasAi in [false, true]) {
      test('the Needs Action folder is ${bobHasAi ? 'created' : 'removed'} while the setting is on and '
          'the shown delegated account ${bobHasAi ? 'has' : 'has no'} AI', () {
        showBobWith({if (bobHasAi) AiCapabilities.aiCapability});

        mailboxDashboardController.setupAINeedsActionSetting(
          options: TMailServerSettingOptions(aiLabelCategorizationEnabled: true),
        );

        expect(
          mailboxDashboardController.mailboxUIAction.value,
          bobHasAi ? isA<AutoCreateActionRequiredFolderMailboxAction>() : isA<AutoRemoveActionRequiredFolderMailboxAction>(),
        );
      });
    }
  });

  group('label push of my WebSocket:', () {
    final session = DelegationFixtures.session();

    void show(AccountId shownAccountId) {
      mailboxDashboardController.sessionCurrent = session;
      mailboxDashboardController.accountId.value = DelegationFixtures.aliceAccountId;
      ActiveAccountSourceFixtures.putForThisTest(session, shownAccountId: shownAccountId);
      when(labelController.isLabelCapabilitySupported(any, any)).thenReturn(true);
      clearInteractions(labelController);
      expect(WebSocketController.instance.isLabelAvailable, isFalse);
    }

    test('SHOULD NOT take the label setting of a delegated account for my socket', () {
      show(DelegationFixtures.bobAccountId);

      expect(mailboxDashboardController.labelPushOfMySocket(true), isFalse);
    });

    test('takes my own label setting while my own account is shown', () {
      show(DelegationFixtures.aliceAccountId);

      expect(mailboxDashboardController.labelPushOfMySocket(true), isTrue);
      expect(mailboxDashboardController.labelPushOfMySocket(false), isFalse);
      verify(labelController.isLabelCapabilitySupported(session, DelegationFixtures.aliceAccountId)).called(1);
    });
  });

  group('shown account:', () {
    setUp(() {
      mailboxDashboardController.sessionCurrent = testSession;
      mailboxDashboardController.accountId.value = testAccountId;
      ActiveAccountSourceFixtures.putShowing(DelegationFixtures.bobAccountId);
      when(quickSearchEmailInteractor.execute(
        any,
        any,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        filter: anyNamed('filter'),
        properties: anyNamed('properties'),
      )).thenAnswer((_) async => Right(QuickSearchEmailSuccess(const [])));
    });

    test('quickSearchEmails searches the shown account, not my own', () async {
      await mailboxDashboardController.quickSearchEmails('invoice');

      verify(quickSearchEmailInteractor.execute(
        any,
        DelegationFixtures.bobAccountId,
        limit: anyNamed('limit'),
        sort: anyNamed('sort'),
        filter: anyNamed('filter'),
        properties: anyNamed('properties'),
      )).called(1);
    });

    test('moveEmailsToFolder moves the selected emails in the shown account', () {
      when(moveMultipleEmailToMailboxInteractor.execute(any, any, any, any))
          .thenAnswer((_) => const Stream.empty());
      mailboxDashboardController.selectedMailbox.value = PresentationMailbox(testMailboxId);

      mailboxDashboardController.moveEmailsToFolder(
        [PresentationEmail(id: EmailId(Id('email-1')))],
        EmailActionType.moveToMailbox,
        selectedMailboxId: MailboxId(Id('destination')),
      );

      verify(moveMultipleEmailToMailboxInteractor.execute(
        any,
        DelegationFixtures.bobAccountId,
        any,
        any,
      )).called(1);
    });

    test('editing a label from its menu edits it in the shown account', () async {
      when(labelController.openLabelMenuAction(any, any, any, any, position: anyNamed('position')))
          .thenAnswer((invocation) async {
        final onLabelActionType = invocation.positionalArguments[3] as OnLabelActionTypeCallback;
        onLabelActionType(invocation.positionalArguments[2] as Label, LabelActionType.edit);
      });
      when(labelController.openEditLabelModal(params: anyNamed('params')))
          .thenAnswer((_) async => null);

      await mailboxDashboardController.openLabelPopupMenuAction(
        _FakeBuildContext(),
        ImagePaths(),
        Label(id: Id('label-1'), displayName: 'Work'),
        RelativeRect.fill,
      );

      final params = verify(labelController.openEditLabelModal(params: captureAnyNamed('params')))
          .captured
          .single as OpenEditLabelModalParams;
      expect(params.accountId, DelegationFixtures.bobAccountId);
    });

    test('trims the recent searches of the shown account', () {
      final cleanupInteractor = _RecordingCleanupRecentSearchCacheInteractor();
      Get.put<CleanupRecentSearchCacheInteractor>(cleanupInteractor);
      addTearDown(() => Get.delete<CleanupRecentSearchCacheInteractor>());
      ActiveAccountSourceFixtures.showForThisTest(DelegationFixtures.bobAccountId);

      mailboxDashboardController.cleanupRecentSearch();

      expect(
        cleanupInteractor.rules.map((rule) => rule.accountId),
        [DelegationFixtures.bobAccountId],
      );
    });
  });
}

class _FakeBuildContext extends Fake implements BuildContext {}

class _RecordingCleanupRecentSearchCacheInteractor extends Fake implements CleanupRecentSearchCacheInteractor {
  final rules = <RecentSearchCleanupRule>[];

  @override
  Stream<Either<Failure, Success>> execute(RecentSearchCleanupRule cleanupRule) {
    rules.add(cleanupRule);
    return const Stream.empty();
  }
}

Function _retryActionOfToast(MockAppToast appToast) {
  final actions = verify(appToast.showToastMessageWithMultipleActions(
    any,
    any,
    actions: captureAnyNamed('actions'),
    backgroundColor: anyNamed('backgroundColor'),
    textColor: anyNamed('textColor'),
    infinityToast: anyNamed('infinityToast'),
  )).captured.single as List<({String? actionName, Function? onActionClick, Widget? actionIcon})>;
  return actions.first.onActionClick!;
}

void _showToastWithAction(MockAppToast appToast) => appToast.showToastMessage(
      any,
      any,
      actionName: anyNamed('actionName'),
      onActionClick: anyNamed('onActionClick'),
      actionIcon: anyNamed('actionIcon'),
      leadingSVGIcon: anyNamed('leadingSVGIcon'),
      leadingSVGIconColor: anyNamed('leadingSVGIconColor'),
      backgroundColor: anyNamed('backgroundColor'),
      textColor: anyNamed('textColor'),
    );

/// A switch view whose account load waits for [load].
class _GatedLoadSwitchView implements AccountSwitchView {
  final load = Completer<void>();

  @override
  bool get hasOpenComposer => false;

  @override
  Future<int> closeComposers(AccountId endedAccountId) async => 0;

  @override
  void blockInput() {}

  @override
  void unblockInput() {}

  @override
  void clearSelectionAndSearch() {}

  @override
  Future<void> loadAccount(account, int switchAttemptId) => load.future;

  @override
  void catchUpAccount(account, int switchAttemptId) {}
}

/// Puts Team/Project in the controller's team tree and returns Project.
PresentationMailbox _putTeamProject(MailboxController controller) {
  final teamNamespace = Namespace('TeamMailbox[team@example.com]');
  final teamRoot = PresentationMailbox(MailboxId(Id('team-root')), name: MailboxName('team'), namespace: teamNamespace);
  final project = PresentationMailbox(
    MailboxId(Id('project')),
    name: MailboxName('Project'),
    parentId: teamRoot.id,
    namespace: teamNamespace,
  );
  controller.teamMailboxesTree.value = MailboxTree(MailboxNode.root()
    ..addChildNode(MailboxNode(teamRoot)..addChildNode(MailboxNode(project))));
  return project;
}
