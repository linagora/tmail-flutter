import 'dart:io';

import 'package:core/utils/platform_info.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/model.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_config.dart';
import 'package:tmail_ui_user/features/caching/utils/caching_constants.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_view_web.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/composer_manager.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/screen_display_mode.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/delegation_ended_handler.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/delegates/composer_delegation_ended_handler.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/providers/composer_cache_data_providers.dart';
import 'package:tmail_ui_user/features/upload/domain/model/upload_task_id.dart';
import 'package:tmail_ui_user/features/upload/presentation/controller/upload_controller.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/upload_file_state.dart';
import 'package:tmail_ui_user/main/providers/app_provider_container.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';

import '../../../../fixtures/delegation_fixtures.dart';

import 'composer_delegation_ended_handler_test.mocks.dart';

mockControllerCallback() => InternalFinalCallback<void>(callback: () {});
const fallbackGenerators = {
  #onStart: mockControllerCallback,
  #onDelete: mockControllerCallback,
};

@GenerateNiceMocks([
  MockSpec<MailboxDashBoardController>(fallbackGenerators: fallbackGenerators),
  MockSpec<ComposerManager>(fallbackGenerators: fallbackGenerators),
  MockSpec<ComposerController>(fallbackGenerators: fallbackGenerators),
  MockSpec<UploadController>(fallbackGenerators: fallbackGenerators),
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockMailboxDashBoardController dashboard;
  late MockComposerManager composerManager;
  late RxMap<String, ComposerView> webComposers;
  const handler = ComposerDelegationEndedHandler();
  final endedAccountId = DelegationFixtures.bobAccountId;
  bool showsMine() => true;

  setUp(() {
    PlatformInfo.isTestingForWeb = true;
    dashboard = MockMailboxDashBoardController();
    composerManager = MockComposerManager();
    webComposers = <String, ComposerView>{}.obs;
    when(dashboard.composerManager).thenReturn(composerManager);
    when(dashboard.twakeAppManager).thenReturn(TwakeAppManager());
    when(composerManager.composers).thenReturn(webComposers);
    Get.put<MailboxDashBoardController>(dashboard);
  });

  tearDown(() {
    PlatformInfo.isTestingForWeb = false;
    Get.reset();
  });

  MockComposerController writingComposer(
    String subject, {
    List<String> attachmentNames = const [],
    AccountId? accountId,
  }) {
    final composer = MockComposerController();
    when(composer.composerAccountId).thenReturn(accountId ?? endedAccountId);
    when(composer.mailboxDashBoardController).thenReturn(dashboard);
    final upload = MockUploadController();
    when(composer.uploadController).thenReturn(upload);
    when(composer.toEmailAddressController).thenReturn(TextEditingController());
    when(composer.ccEmailAddressController).thenReturn(TextEditingController());
    when(composer.bccEmailAddressController).thenReturn(TextEditingController());
    when(composer.replyToEmailAddressController).thenReturn(TextEditingController());
    when(composer.subjectEmail).thenReturn(Rxn<String>(subject));
    when(composer.readContentInEditor()).thenAnswer((_) async => '<p>$subject</p>');
    when(composer.hasRequestReadReceipt).thenReturn(RxBool(false));
    when(composer.isMarkAsImportant).thenReturn(RxBool(false));
    when(composer.screenDisplayMode).thenReturn(Rx(ScreenDisplayMode.normal));
    when(composer.composerArguments).thenReturn(Rxn());
    when(composer.identitySelected).thenReturn(Rxn<Identity>());
    when(upload.listUploadAttachments).thenReturn(RxList([
      for (final name in attachmentNames) UploadFileState(UploadTaskId(name), attachment: Attachment(name: name)),
    ]));
    when(upload.mapInlineAttachments).thenReturn({});
    return composer;
  }

  void openWebComposer(String id, ComposerController composer) {
    Get.put<ComposerController>(composer, tag: id);
    webComposers[id] = ComposerView(key: Key(id), composerId: id);
  }

  List<String?> reopenedSubjects() => verify(composerManager.addComposer(captureAny))
      .captured
      .map((arguments) => (arguments as ComposerArguments).presentationEmail?.subject)
      .toList();

  test('keeps every open web composer and reopens them only once the user is in their own mailbox', () async {
    openWebComposer('composer-1', writingComposer('Budget', attachmentNames: ['notes.pdf']));
    openWebComposer('composer-2', writingComposer('Agenda', attachmentNames: ['slides.key']));

    final afterLeave = await handler.beforeLeave(endedAccountId);

    verifyNever(composerManager.addComposer(any));

    final handling = await afterLeave!(showsMine);

    expect(handling.keptComposerCount, 2);
    expect(handling.droppedAttachmentNames, ['notes.pdf', 'slides.key']);
    expect(reopenedSubjects(), ['Budget', 'Agenda']);
    expect(dashboard.twakeAppManager.hasComposer, isTrue);
  });

  test('reopens as a browser composer without the identity of the ended mailbox', () async {
    openWebComposer('composer-1', writingComposer('Budget'));
    final afterLeave = await handler.beforeLeave(endedAccountId);
    when(dashboard.listIdentities).thenReturn([]);

    await afterLeave!(showsMine);

    final arguments = verify(composerManager.addComposer(captureAny)).captured.single as ComposerArguments;
    expect(arguments.emailActionType, EmailActionType.reopenComposerBrowser);
    expect(arguments.selectedIdentityId, isNull);
  });

  test('keeps the open mobile composer route too', () async {
    Get.put<ComposerController>(writingComposer('Budget'));
    final afterLeave = await handler.beforeLeave(endedAccountId);

    expect((await afterLeave!(showsMine)).keptComposerCount, 1);
  });

  test('reopens the mobile composer only once the route it left has released its controller', () {
    Get.testMode = true;
    addTearDown(() => Get.testMode = false);
    fakeAsync((async) {
      PlatformInfo.isTestingForWeb = false;
      Get.put<ComposerController>(writingComposer('Budget'));
      late AfterDelegationLeft afterLeave;
      handler.beforeLeave(endedAccountId).then((value) => afterLeave = value!);
      async.flushMicrotasks();
      var reopened = false;

      afterLeave(showsMine).then((_) => reopened = true);
      async.elapse(const Duration(milliseconds: 300));
      expect(reopened, isFalse);

      Get.delete<ComposerController>();
      async.elapse(const Duration(milliseconds: 50));
      expect(reopened, isTrue);
    });
  });

  test('SHOULD NOT wait forever for a mobile composer controller that is never released', () {
    Get.testMode = true;
    addTearDown(() => Get.testMode = false);
    fakeAsync((async) {
      PlatformInfo.isTestingForWeb = false;
      Get.put<ComposerController>(writingComposer('Budget'));
      late AfterDelegationLeft afterLeave;
      handler.beforeLeave(endedAccountId).then((value) => afterLeave = value!);
      async.flushMicrotasks();
      DelegationEndedHandling? handling;

      afterLeave(showsMine).then((value) => handling = value);
      async.elapse(const Duration(seconds: 9));
      expect(handling, isNull);
      async.elapse(const Duration(seconds: 1));

      // Its controller would be deleted under the reopened composer, so it counts as lost.
      expect(handling?.keptComposerCount, 0);
    });
  });

  test('SHOULD NOT keep waiting for the left route once the user picks another mailbox', () {
    Get.testMode = true;
    addTearDown(() => Get.testMode = false);
    fakeAsync((async) {
      PlatformInfo.isTestingForWeb = false;
      Get.put<ComposerController>(writingComposer('Budget'));
      late AfterDelegationLeft afterLeave;
      handler.beforeLeave(endedAccountId).then((value) => afterLeave = value!);
      async.flushMicrotasks();
      var mineShown = true;
      DelegationEndedHandling? handling;

      afterLeave(() => mineShown).then((value) => handling = value);
      async.elapse(const Duration(milliseconds: 100));
      mineShown = false;
      async.elapse(const Duration(milliseconds: 50));

      expect(handling?.keptComposerCount, 0);
    });
  });

  test('SHOULD NOT count a composer it could not read, and still keeps the others', () async {
    final broken = writingComposer('Broken');
    when(broken.readContentInEditor()).thenThrow(StateError('editor gone'));
    openWebComposer('composer-1', broken);
    openWebComposer('composer-2', writingComposer('Agenda'));

    final handling = await (await handler.beforeLeave(endedAccountId))!(showsMine);

    expect(handling.keptComposerCount, 1);
    expect(reopenedSubjects(), ['Agenda']);
  });

  test('keeps a composer opened on the ended mailbox while another one is carried over', () async {
    final budget = writingComposer('Budget');
    when(budget.readContentInEditor()).thenAnswer((_) async {
      openWebComposer('composer-2', writingComposer('Agenda'));
      return '<p>Budget</p>';
    });
    openWebComposer('composer-1', budget);

    final handling = await (await handler.beforeLeave(endedAccountId))!(showsMine);

    expect(handling.keptComposerCount, 2);
    expect(reopenedSubjects(), ['Budget', 'Agenda']);
  });

  test('SHOULD NOT carry over a mobile composer opened on another mailbox while one is carried over', () async {
    final mine = writingComposer('Mine', accountId: DelegationFixtures.aliceAccountId);
    final budget = writingComposer('Budget');
    when(budget.readContentInEditor()).thenAnswer((_) async {
      Get.delete<ComposerController>(force: true);
      Get.put<ComposerController>(mine);
      return '<p>Budget</p>';
    });
    Get.put<ComposerController>(budget);

    final handling = await (await handler.beforeLeave(endedAccountId))!(showsMine);

    expect(handling.keptComposerCount, 1);
    expect(reopenedSubjects(), ['Budget']);
    verifyNever(mine.readContentInEditor());
  });

  test('SHOULD NOT reopen nor count the composers left once my mailbox is no longer shown', () async {
    openWebComposer('composer-1', writingComposer('Budget', attachmentNames: ['notes.pdf']));
    openWebComposer('composer-2', writingComposer('Agenda', attachmentNames: ['slides.key']));
    final afterLeave = await handler.beforeLeave(endedAccountId);
    var checks = 0;

    final handling = await afterLeave!(() => checks++ == 0);

    expect(reopenedSubjects(), ['Budget']);
    expect(handling, const DelegationEndedHandling(keptComposerCount: 1, droppedAttachmentNames: ['notes.pdf']));
  });

  Future<void> expectOnlyAgendaKeptBeside(MockComposerController skipped) async {
    openWebComposer('composer-1', skipped);
    openWebComposer('composer-2', writingComposer('Agenda'));

    final handling = await (await handler.beforeLeave(endedAccountId))!(showsMine);

    expect(handling.keptComposerCount, 1);
    expect(reopenedSubjects(), ['Agenda']);
    verifyNever(skipped.readContentInEditor());
  }

  test('SHOULD NOT carry over a web composer of another account', () async {
    await expectOnlyAgendaKeptBeside(writingComposer('Mine', accountId: DelegationFixtures.aliceAccountId));
  });

  for (final (state, stub) in <(String, void Function(MockComposerController))>[
    ('still loads its body', (composer) => when(composer.isEmailBodyNotReady).thenReturn(true)),
    ('failed to load its body', (composer) => when(composer.isEditedEmailContentLoadFailed).thenReturn(true)),
  ]) {
    test('SHOULD NOT keep a composer that $state, its empty editor is not the draft', () async {
      final loading = writingComposer('Loading');
      stub(loading);

      await expectOnlyAgendaKeptBeside(loading);
    });
  }

  group('mobile composer snapshot:', () {
    final session = DelegationFixtures.session();
    final composerCacheRepository = appProviderContainer.read(composerCacheRepositoryProvider);
    late Directory hiveDirectory;

    setUp(() => Get.testMode = true);

    setUpAll(() async {
      hiveDirectory = Directory.systemTemp.createTempSync('composer_delegation_ended_handler_test');
      await HiveCacheConfig.instance.setUp(cachePath: hiveDirectory.path);
    });

    tearDownAll(() async {
      await IsolatedHive.close();
      hiveDirectory.deleteSync(recursive: true);
    });

    tearDown(() async {
      Get.testMode = false;
      await IsolatedHive.deleteBoxFromDisk(CachingConstants.composerHiveCacheBoxName);
    });


    Future<List<ComposerCache>> savedSnapshots() =>
        composerCacheRepository.getComposerCache(endedAccountId, session.username);

    Future<void> openMobileComposer(MockComposerController composer) async {
      PlatformInfo.isTestingForWeb = false;
      when(composer.autoSaveComposerId).thenReturn('composer-1');
      when(dashboard.sessionCurrent).thenReturn(session);
      Get.put<ComposerController>(composer);
      await composerCacheRepository.saveComposerCache(
        endedAccountId,
        session.username,
        ComposerCache(composerId: 'composer-1'),
      );
    }

    test('drops the snapshot of the ended mailbox once the composer reopened', () async {
      await openMobileComposer(writingComposer('Budget'));
      final afterLeave = await handler.beforeLeave(endedAccountId);
      expect(await savedSnapshots(), isNotEmpty);
      Get.delete<ComposerController>(force: true);

      await afterLeave!(showsMine);

      expect(await savedSnapshots(), isEmpty);
    });

    test('drops the snapshot when another mailbox is shown, the composer then counts as lost', () async {
      await openMobileComposer(writingComposer('Budget'));
      final afterLeave = await handler.beforeLeave(endedAccountId);
      Get.delete<ComposerController>(force: true);

      final handling = await afterLeave!(() => false);

      expect(handling.keptComposerCount, 0);
      expect(await savedSnapshots(), isEmpty);
    });

    test('drops the snapshot and reopens nothing when the left composer route stays open', () async {
      await openMobileComposer(writingComposer('Budget'));
      final afterLeave = await handler.beforeLeave(endedAccountId);

      final handling = await afterLeave!(showsMine);

      expect(handling.keptComposerCount, 0);
      verifyNever(composerManager.addComposer(any));
      expect(await savedSnapshots(), isEmpty);
    });

    test('drops the snapshot of a composer it could not keep, which already counts as lost', () async {
      final broken = writingComposer('Broken');
      when(broken.readContentInEditor()).thenThrow(StateError('editor gone'));
      await openMobileComposer(broken);

      expect(await handler.beforeLeave(endedAccountId), isNull);

      expect(await savedSnapshots(), isEmpty);
    });
  });

  test('SHOULD NOT keep anything when no composer is open', () async {
    expect(await handler.beforeLeave(endedAccountId), isNull);
  });

  test('SHOULD NOT keep anything once the dashboard is gone', () async {
    Get.delete<MailboxDashBoardController>(force: true);

    expect(await handler.beforeLeave(endedAccountId), isNull);
  });
}
