import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/drive_save_scope_key.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_intent_client_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_lookup_asked_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/drive_save_scope.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/widgets/save_to_drive_attachment_chip.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/providers/workplace/workplace_access_mode_runner_provider.dart';
import 'package:workplace/domain/entity/drive_stored_file.dart';
import 'package:workplace/domain/entity/drive_upload_outcome.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/saved_to_drive_keyword_provider.dart';
import 'package:model/email/presentation_email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import '../notifier/drive_save_session_fakes.dart';

class _LoadingController extends Fake implements SingleEmailController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
  @override
  final attachmentsViewState = RxMap<Id, Either<Failure, Success>>({
    Id('blob-1'): Right<Failure, Success>(LoadingState()),
  });
}

class _SvgBundle extends CachingAssetBundle {
  static const _svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>';

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
}

void main() {
  final account = ActiveAccount.personal(DelegationFixtures.session());
  final attachment = Attachment(name: 'report.pdf', blobId: Id('blob-1'), size: UnsignedInt(10));

  late FakeDriveIntentClient client;
  late List<Attachment> viewed;

  setUp(() {
    client = FakeDriveIntentClient();
    viewed = [];
  });

  ProviderContainer? openContainer;

  tearDown(Get.reset);

  // Disposed inside the test so the results store's eviction timer does not outlive it.
  void chipTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      openContainer?.dispose();
      openContainer = null;
    });
  }

  Future<void> pump(
    WidgetTester tester, {
    Map<KeyWordIdentifier, bool>? keywords,
    FakeKeywordEmailRepository? keywordRepository,
  }) async {
    final container = ProviderContainer(
      overrides: [
        driveIntentClientProvider.overrideWithValue(client),
        savedToDriveKeywordRepositoryProvider
            .overrideWithValue(keywordRepository ?? FakeKeywordEmailRepository()),
        workplaceAccessModeRunnerProvider.overrideWithValue(FakeWorkplaceAccessModeRunner()),
        blobAccessOverride(FakeUnauthenticatedBlobAccessApi()),
        saveToDriveAvailabilityProvider.overrideWithValue(SaveToDriveAvailability(
          account: account,
          platformUrl: Uri.https('drive.example.com'),
          unsupported: const {},
        )),
      ],
    );
    openContainer = container;
    container.read(activeAccountProvider.notifier).applySession(account.session);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: DefaultAssetBundle(
        bundle: _SvgBundle(),
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Scaffold(
            body: DriveSaveScope(
              scopeKey: DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
              child: SaveToDriveAttachmentChip(
                attachment: attachment,
                email: PresentationEmail(id: EmailId(Id('email-1')), keywords: keywords),
                imagePaths: ImagePaths(),
                viewAttachmentAction: viewed.add,
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  /// The view starts the LOOKUP of an email with the keyword when it shows it.
  void markLookupAsked() => openContainer!
      .read(driveLookupAskedProvider(
        DriveSaveScopeKey(accountId: account.accountId, anchorId: 'email-1'),
      ).notifier)
      .mark(SaveToDriveTarget.emailKeyOf(account.accountId, EmailId(Id('email-1'))));

  LinagoraAttachmentDriveState driveState(WidgetTester tester) =>
      tester.widget<LinagoraAttachmentChip>(find.byType(LinagoraAttachmentChip)).data.driveState;

  chipTest('pressing Save shows saving, then saved', (tester) async {
    final upload = Completer<DriveUploadOutcome>();
    client.outcomes['blob-1'] = upload.future;
    await pump(tester);
    expect(driveState(tester), LinagoraAttachmentDriveState.idle);

    await tester.tap(find.bySemanticsLabel('Save to Drive'));
    await tester.pump();
    expect(driveState(tester), LinagoraAttachmentDriveState.saving);

    upload.complete(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await tester.pump();
    await tester.pump();
    expect(driveState(tester), LinagoraAttachmentDriveState.saved);
  });

  chipTest('a file that failed to save returns to idle', (tester) async {
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadNotSaved(DriveNotSavedReason.sizeMismatch));
    await pump(tester);

    await tester.tap(find.bySemanticsLabel('Save to Drive'));
    await tester.pump();
    await tester.pump();

    expect(driveState(tester), LinagoraAttachmentDriveState.idle);
  });

  chipTest('a tap on the file while it downloads is ignored', (tester) async {
    Get.put<SingleEmailController>(_LoadingController());
    await pump(tester);

    await tester.tap(find.text('report.pdf'), warnIfMissed: false);
    await tester.pump();

    expect(viewed, isEmpty);
  });

  chipTest('a tap on the file opens it when nothing runs', (tester) async {
    await pump(tester);

    await tester.tap(find.text('report.pdf'));
    await tester.pump();

    expect(viewed, [attachment]);
  });

  chipTest('a save sets the savedtodrive keyword the email lacks', (tester) async {
    final keywordRepository = FakeKeywordEmailRepository();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await pump(tester, keywordRepository: keywordRepository);

    await tester.tap(find.bySemanticsLabel('Save to Drive'));
    await tester.pump();
    await tester.pump();

    expect(keywordRepository.markedEmailIds, [EmailId(Id('email-1'))]);
  });

  chipTest('a save does not set the keyword the email already has', (tester) async {
    final keywordRepository = FakeKeywordEmailRepository();
    client.outcomes['blob-1'] =
        Future.value(const DriveUploadSaved(DriveStoredFile(fileId: 'f')));
    await pump(
      tester,
      keywords: {savedToDriveKeyword: true},
      keywordRepository: keywordRepository,
    );
    expect(driveState(tester), LinagoraAttachmentDriveState.checking);
    markLookupAsked();
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Save to Drive'));
    await tester.pump();
    await tester.pump();

    expect(driveState(tester), LinagoraAttachmentDriveState.saved);
    expect(keywordRepository.markedEmailIds, isEmpty);
  });
}
